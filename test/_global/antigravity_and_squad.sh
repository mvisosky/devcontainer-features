#!/usr/bin/env bash
set -e

source dev-container-features-test-lib

check "agy is installed" command -v agy
check "agy prints version" agy --version
check "squad is installed" command -v squad
check "squad prints version" squad --version
check "uv is installed" command -v uv
check "uv prints version" uv --version
check "uvx is installed" command -v uvx
check "uvx prints version" uvx --version
check "gh is installed" command -v gh
check "copilot is installed" command -v copilot

check "squad init projects antigravity and copilot files" bash -c '
  set -euo pipefail
  tmp_dir="$(mktemp -d)"
  trap "rm -rf \"${tmp_dir}\"" EXIT
  cd "${tmp_dir}"
  git init -q
  squad init --client antigravity,copilot >/dev/null
  test -d .squad
  test -f .agents/agents/squad.md
  test -f GEMINI.md
  test -f .github/agents/squad.agent.md
  test -f .mcp.json
'

reportResults
