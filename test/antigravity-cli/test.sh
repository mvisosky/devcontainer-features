#!/usr/bin/env bash
set -e

source dev-container-features-test-lib

check "agy is installed and executable" command -v agy
check "agy prints version" agy --version

reportResults
