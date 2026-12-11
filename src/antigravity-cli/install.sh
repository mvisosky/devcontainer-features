#!/usr/bin/env bash
set -euo pipefail

VERSION="${VERSION:-latest}"
INSTALLKEYRINGDEPS="${INSTALLKEYRINGDEPS:-true}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIR="/usr/local/bin"
BINARY_PATH="${TARGET_DIR}/agy"

install_os_deps() {
    if command -v apt-get >/dev/null 2>&1; then
        local pkgs=(ca-certificates curl tar)
        if [ "${INSTALLKEYRINGDEPS}" = "true" ]; then
            pkgs+=(dbus-x11 libsecret-tools)
        fi
        export DEBIAN_FRONTEND=noninteractive
        apt-get update
        apt-get install -y --no-install-recommends "${pkgs[@]}"
        rm -rf /var/lib/apt/lists/*
    elif command -v apk >/dev/null 2>&1; then
        apk add --no-cache ca-certificates curl bash tar
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y ca-certificates curl tar
        dnf clean all
    elif command -v microdnf >/dev/null 2>&1; then
        microdnf install -y ca-certificates curl tar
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

install_from_pinned_manifest() {
    local manifest_file="${SCRIPT_DIR}/pinned-manifests.json"
    local platform
    platform="$(detect_platform)"

    local pinned_version url sha256 sha512
    pinned_version="$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "${manifest_file}" | head -n 1)"

    # Extract url and checksum (sha256 or sha512) for the detected platform using awk (no jq dependency required)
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

    sha512="$(awk -v plat="\"${platform}\"" '
        $0 ~ plat { in_block=1; next }
        in_block && /}/ { in_block=0 }
        in_block && /"sha512"/ {
            sub(/.*"sha512"[[:space:]]*:[[:space:]]*"/, "")
            sub(/".*/, "")
            print
            exit
        }
    ' "${manifest_file}")"

    if [ -z "${url}" ] || { [ -z "${sha256}" ] && [ -z "${sha512}" ]; }; then
        echo "ERROR: Pinned manifest missing url or checksum for platform '${platform}'." >&2
        exit 1
    fi

    echo "Installing pinned Antigravity CLI v${pinned_version} (${platform})..."
    local tmp_dir
    tmp_dir="$(mktemp -d)"
    trap 'rm -rf "${tmp_dir}"' EXIT

    local archive="${tmp_dir}/agy.tar.gz"
    curl -fsSL -o "${archive}" "${url}"

    if [ -n "${sha256}" ]; then
        local actual_sha256
        actual_sha256="$(sha256sum "${archive}" | awk '{print $1}')"
        if [ "${actual_sha256}" != "${sha256}" ]; then
            echo "ERROR: SHA-256 checksum mismatch for Antigravity CLI v${pinned_version}." >&2
            exit 1
        fi
    else
        local actual_sha512
        actual_sha512="$(sha512sum "${archive}" | awk '{print $1}')"
        if [ "${actual_sha512}" != "${sha512}" ]; then
            echo "ERROR: SHA-512 checksum mismatch for Antigravity CLI v${pinned_version}." >&2
            exit 1
        fi
    fi

    tar -xzf "${archive}" -C "${tmp_dir}" antigravity
    install -m 0755 "${tmp_dir}/antigravity" "${BINARY_PATH}"
    rm -rf "${tmp_dir}"
    trap - EXIT
}

install_latest_via_bootstrapper() {
    echo "Installing latest Antigravity CLI via official installer..."
    rm -f "${BINARY_PATH}"
    curl -fsSL https://antigravity.google/cli/install.sh | bash -s -- --dir "${TARGET_DIR}"
    chmod 0755 "${BINARY_PATH}"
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
    echo "WARNING: Requested Antigravity CLI version '${VERSION}' does not match bundled pinned manifest ('${PINNED_VERSION:-none}')." >&2
    echo "Falling back to official installer (which installs the latest release)." >&2
    install_latest_via_bootstrapper
    INSTALLED_VERSION="$("${BINARY_PATH}" --version | head -n 1 | tr -d '[:space:]')"
    if [ "${INSTALLED_VERSION}" != "${VERSION}" ]; then
        echo "ERROR: Requested version '${VERSION}', but official installer provided '${INSTALLED_VERSION}'." >&2
        echo "Use the published feature tag matching '${VERSION}' (e.g. antigravity-cli:${VERSION}) or set version='latest'." >&2
        exit 1
    fi
fi

INSTALLED_VERSION="$("${BINARY_PATH}" --version | head -n 1 | tr -d '[:space:]')"
if [ "${VERSION}" != "latest" ] && [ "${VERSION}" != "pinned" ] && [ "${INSTALLED_VERSION}" != "${VERSION}" ]; then
    echo "ERROR: Expected Antigravity CLI version '${VERSION}', but installed '${INSTALLED_VERSION}'." >&2
    exit 1
fi

echo "Installed Antigravity CLI: ${INSTALLED_VERSION}"
