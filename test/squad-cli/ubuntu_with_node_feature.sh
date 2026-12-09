#!/usr/bin/env bash
set -e

source dev-container-features-test-lib

check "node is installed" command -v node
check "squad is installed and executable" command -v squad
check "squad prints version" squad --version

reportResults
