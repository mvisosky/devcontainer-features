#!/usr/bin/env bash
set -e

source dev-container-features-test-lib

check "uv is installed and executable" command -v uv
check "uv prints version" uv --version
check "uvx is installed and executable" command -v uvx
check "uvx prints version" uvx --version

reportResults
