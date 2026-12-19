#!/usr/bin/env bash
set -euo pipefail

VERSION="${VERSION:-latest}"
VERSION="${VERSION#v}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIR="/usr/local/bin"
UV_PATH="${TARGET_DIR}/uv"
UVX_PATH="${TARGET_DIR}/uvx"

install_os_deps() {
    if command -v apt-get >/dev/null 2>&1; then
        export DEBIAN_FRONTEND=noninteractive
        apt-get update
        apt-get install -y --no-install-recommends ca-certificates curl tar
        rm -rf /var/lib/apt/lists/*
    elif command -v apk >/dev/null 2>&1; then
        apk add --no-cache ca-certificates curl bash tar
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y ca-certificates curl tar gzip
        dnf clean all
    elif command -v microdnf >/dev/null 2>&1; then
        microdnf install -y ca-certificates curl tar gzip
        microdnf clean all
    fi
}

detect_platform() {
    local arch
    case "$(uname -m)" in
        x86_64|amd64) arch="amd64" ;;
        arm64|aarch64) arch="arm64" ;;
        *)
            echo "ERROR: Unsupported architecture: $(uname -m)" >&2
            exit 1
            ;;
    esac

    if [ -f /lib/libc.musl-x86_64.so.1 ] || [ -f /lib/libc.musl-aarch64.so.1 ] || ldd /bin/ls 2>&1 | grep -q musl; then
        echo "linux_${arch}_musl"
    else
        echo "linux_${arch}"
    fi
}

platform_to_target_triple() {
    case "$1" in
        linux_amd64) echo "x86_64-unknown-linux-gnu" ;;
        linux_arm64) echo "aarch64-unknown-linux-gnu" ;;
        linux_amd64_musl) echo "x86_64-unknown-linux-musl" ;;
        linux_arm64_musl) echo "aarch64-unknown-linux-musl" ;;
        *)
            echo "ERROR: Unsupported platform: $1" >&2
            exit 1
            ;;
    esac
}

install_archive_with_sha256() {
    local url="$1"
    local expected_sha256="$2"
    local label="$3"

    TMP_DIR="$(mktemp -d)"
    trap 'rm -rf "${TMP_DIR:-}"' EXIT

    local archive="${TMP_DIR}/uv.tar.gz"
    curl -fsSL -o "${archive}" "${url}"

    local actual_sha256
    actual_sha256="$(sha256sum "${archive}" | awk '{print $1}' | tr '[:upper:]' '[:lower:]')"
    expected_sha256="$(printf '%s' "${expected_sha256}" | tr '[:upper:]' '[:lower:]')"
    if [ "${actual_sha256}" != "${expected_sha256}" ]; then
        echo "ERROR: SHA-256 checksum mismatch for ${label}." >&2
        exit 1
    fi

    tar -xzf "${archive}" -C "${TMP_DIR}"

    local uv_bin uvx_bin
    uv_bin="$(find "${TMP_DIR}" -maxdepth 2 -type f -name uv | head -n 1)"
    uvx_bin="$(find "${TMP_DIR}" -maxdepth 2 -type f -name uvx | head -n 1)"
    if [ -z "${uv_bin}" ] || [ -z "${uvx_bin}" ]; then
        echo "ERROR: Extracted uv archive for ${label} did not contain 'uv' and 'uvx' binaries." >&2
        exit 1
    fi

    install -m 0755 "${uv_bin}" "${UV_PATH}"
    install -m 0755 "${uvx_bin}" "${UVX_PATH}"
    rm -rf "${TMP_DIR}"
    unset TMP_DIR
    trap - EXIT
}

install_from_pinned_manifest() {
    local manifest_file="${SCRIPT_DIR}/pinned-manifests.json"
    local platform
    platform="$(detect_platform)"

    local pinned_version url sha256
    pinned_version="$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "${manifest_file}" | head -n 1)"

    # Extract url and sha256 for the detected platform using awk (no jq dependency required)
    url="$(awk -v plat="\"${platform}\"" '
        $0 ~ plat { in_block=1; next }
        in_block && /}/ { in_block=0 }
        in_block && /"url"/ {
            sub(/.*"url"[[:space:]]*:[[:space:]]*"/, "")
            sub(/".*/, "")
            print
            exit
        }
    ' "${manifest_file}")"

    sha256="$(awk -v plat="\"${platform}\"" '
        $0 ~ plat { in_block=1; next }
        in_block && /}/ { in_block=0 }
        in_block && /"sha256"/ {
            sub(/.*"sha256"[[:space:]]*:[[:space:]]*"/, "")
            sub(/".*/, "")
            print
            exit
        }
    ' "${manifest_file}")"

    if [ -z "${url}" ] || [ -z "${sha256}" ]; then
        echo "ERROR: Pinned manifest missing url or sha256 checksum for platform '${platform}'." >&2
        exit 1
    fi

    echo "Installing pinned uv v${pinned_version} (${platform})..."
    install_archive_with_sha256 "${url}" "${sha256}" "uv v${pinned_version}"
}

install_specific_version() {
    local requested_version="$1"
    if [[ ! "${requested_version}" =~ ^[0-9]+\.[0-9]+\.[0-9]+([-.][0-9A-Za-z.]+)?$ ]]; then
        echo "ERROR: Invalid uv version '${requested_version}'. Expected semver (e.g. 0.14.0) or 'latest'." >&2
        exit 1
    fi

    local platform target_triple base_url archive_url sha256_url expected_sha256
    platform="$(detect_platform)"
    target_triple="$(platform_to_target_triple "${platform}")"
    base_url="https://github.com/astral-sh/uv/releases/download/${requested_version}"
    archive_url="${base_url}/uv-${target_triple}.tar.gz"
    sha256_url="${archive_url}.sha256"

    echo "Installing uv v${requested_version} (${platform}) from GitHub Releases..."
    expected_sha256="$(curl -fsSL "${sha256_url}" | awk '{print $1}' | head -n 1)"
    if [[ ! "${expected_sha256}" =~ ^[0-9a-fA-F]{64}$ ]]; then
        echo "ERROR: Failed to fetch a valid SHA-256 checksum from ${sha256_url}." >&2
        exit 1
    fi

    install_archive_with_sha256 "${archive_url}" "${expected_sha256}" "uv v${requested_version}"
}

install_latest_via_bootstrapper() {
    echo "Installing latest uv via official Astral installer..."
    rm -f "${UV_PATH}" "${UVX_PATH}"
    curl -fsSL https://astral.sh/uv/install.sh | UV_UNMANAGED_INSTALL="${TARGET_DIR}" sh
    chmod 0755 "${UV_PATH}" "${UVX_PATH}"
}

install_os_deps
mkdir -p "${TARGET_DIR}"

PINNED_MANIFEST="${SCRIPT_DIR}/pinned-manifests.json"
PINNED_VERSION=""
if [ -f "${PINNED_MANIFEST}" ]; then
    PINNED_VERSION="$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "${PINNED_MANIFEST}" | head -n 1)"
fi

if [ "${VERSION}" = "latest" ]; then
    install_latest_via_bootstrapper
elif [ -n "${PINNED_VERSION}" ] && { [ "${VERSION}" = "${PINNED_VERSION}" ] || [ "${VERSION}" = "pinned" ]; }; then
    install_from_pinned_manifest
else
    install_specific_version "${VERSION}"
fi

INSTALLED_VERSION="$("${UV_PATH}" --version | head -n 1 | awk '{print $2}')"
if [ "${VERSION}" != "latest" ] && [ "${VERSION}" != "pinned" ] && [ "${INSTALLED_VERSION}" != "${VERSION}" ]; then
    echo "ERROR: Expected uv version '${VERSION}', but installed '${INSTALLED_VERSION}'." >&2
    exit 1
fi

"${UVX_PATH}" --version >/dev/null
echo "Installed uv: ${INSTALLED_VERSION}"
