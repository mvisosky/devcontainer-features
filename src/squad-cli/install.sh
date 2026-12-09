#!/usr/bin/env bash
set -euo pipefail

VERSION="${VERSION:-latest}"
PACKAGE="@bradygaster/squad-cli"

if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then
    echo "ERROR: Node.js (>= 22.5.0) and npm are required before installing squad-cli." >&2
    echo "Use a Node 22+ base image or include 'ghcr.io/devcontainers/features/node:1' in your devcontainer.json." >&2
    exit 1
fi

NODE_VERSION="$(node -p "process.versions.node")"
NODE_MAJOR="$(echo "${NODE_VERSION}" | cut -d. -f1)"
NODE_MINOR="$(echo "${NODE_VERSION}" | cut -d. -f2)"
if [ "${NODE_MAJOR}" -lt 22 ] || { [ "${NODE_MAJOR}" -eq 22 ] && [ "${NODE_MINOR}" -lt 5 ]; }; then
    echo "ERROR: @bradygaster/squad-cli requires Node.js >= 22.5.0, found v${NODE_VERSION}." >&2
    exit 1
fi

echo "Installing ${PACKAGE}@${VERSION}..."
npm install -g "${PACKAGE}@${VERSION}"
npm cache clean --force

INSTALLED_VERSION="$(squad --version | head -n 1 | tr -d '[:space:]')"
if [ "${VERSION}" != "latest" ] && [ "${INSTALLED_VERSION}" != "${VERSION}" ]; then
    echo "ERROR: Expected Squad CLI version '${VERSION}', but installed '${INSTALLED_VERSION}'." >&2
    exit 1
fi

echo "Installed Squad CLI: ${INSTALLED_VERSION}"
