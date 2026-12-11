---
name: add-devcontainer-feature
description: >-
  Scaffolds a new standalone Dev Container Feature in this repository,
  including install script, tests, CI matrix wiring, optional upstream
  version checking, and README updates. Use when the user asks to add a
  new feature or CLI tool to this collection.
---

# Add a Dev Container Feature

Follow this procedure whenever adding a new feature `<id>` under `src/<id>/`.
Respect all invariants in `AGENTS.md` (1:1 upstream versioning, minimal base
image compatibility, LF line endings).

## 1. Confirm Feature Inputs

Before writing files, confirm or determine:
- **Feature ID** (`<id>`, lowercase kebab-case, e.g. `my-cli`)
- **Upstream distribution method**:
  - Package manager (e.g. npm/pip/cargo) — follow `src/squad-cli/` as reference
  - Standalone binary archive — follow `src/antigravity-cli/` as reference (include `pinned-manifests.json` with `url` + `sha256` or `sha512` per Linux target)
- **Initial upstream version** (exact semver)
- **Prerequisites & `installsAfter`** (e.g. `common-utils`, `node`, `python`)
- **Feature options** (always include `version` defaulting to the exact upstream version with `proposals: ["<version>", "latest"]`)
- **Whether to track upstream releases** in `.github/workflows/check-upstream.yml`

## 2. Create Feature Files (`src/<id>/`)

1. **`src/<id>/devcontainer-feature.json`**
   - Set `id`, `version`, `name`, `description`, `documentationURL`, `options`, and `installsAfter`.
   - Match `.version`, `.options.version.default`, and `.options.version.proposals[0]` to the exact upstream CLI version.
2. **`src/<id>/pinned-manifests.json`** *(only for standalone binary downloads)*
   - Store `version` and `platforms` (`linux_amd64`, `linux_arm64`, `linux_amd64_musl`, `linux_arm64_musl`) with `url` and `sha256` (or `sha512`).
3. **`src/<id>/install.sh`**
   - Start with `#!/usr/bin/env bash` and `set -euo pipefail`.
   - Validate runtime preconditions (like Node version checks) with clear error messages if applicable.
   - Avoid adding `jq` as an install-time dependency; keep compatible with minimal containers (`apt-get`, `apk`, `dnf`, `microdnf`).
   - Verify SHA-256 / SHA-512 checksums when installing from `pinned-manifests.json`.
   - Verify the installed CLI version (`<cli> --version`) whenever `VERSION` is not `latest`.

## 3. Add Tests (`test/<id>/` and `test/_global/`)

1. **`test/<id>/test.sh`**
   - Source `dev-container-features-test-lib`, assert the binary is on `PATH`, verify `--version`, and call `reportResults`.
2. **`test/<id>/scenarios.json`** *(if needed)*
   - Add scenario tests for alternate base images (e.g. Ubuntu Noble) or non-default options.
3. **`test/_global/scenarios.json` & `test/_global/*.sh`** *(if the feature composes with existing features)*
   - Add `<id>` to combined scenarios and assert it works alongside `antigravity-cli` and `squad-cli`.

## 4. Wire CI Workflows

1. **`.github/workflows/test.yaml`**
   - Add matrix entries under `test-features` covering Debian Bookworm and Ubuntu Noble (matching the feature's base image requirements).
2. **`.github/workflows/check-upstream.yml`** *(if tracking upstream releases)*
   - Add `<id>` to `workflow_dispatch.inputs.feature.options` (and an optional `<id>_version` input defaulting to `"latest"` if version-targeting is supported).
   - Add a job that checks the upstream version using `gh api` (for GitHub Releases) or the upstream package registry, applying a non-starving **7-day release cooldown** when `skip_cooldown` is `false` and never downgrading below the current version.
   - Update `src/<id>/devcontainer-feature.json` (and `pinned-manifests.json` if used), and open/update a `bump/<id>` PR via the **commit-SHA-pinned** `peter-evans/create-pull-request` action using `secrets.PR_AUTOMATION_TOKEN || secrets.GITHUB_TOKEN`.
   - Reuse the exact 40-character commit SHAs already pinned in `.github/workflows/` for all `uses:` steps (never introduce unpinned mutable tags).
3. **`.github/workflows/release.yaml`**
   - No changes normally needed: it publishes everything in `./src` via the SHA-pinned `devcontainers/action`, which automatically creates `feature_<id>_<version>` Git tags for newly published versions.

## 5. Update Documentation

- Update the feature table and example `devcontainer.json` in `README.md`.
- Update `AGENTS.md` only if the new feature introduces a new repo-wide invariant.

## 6. Validate Before Finishing

1. Verify every new/edited `.json` file parses cleanly.
2. Verify `.version` matches `.options.version.default`, `.options.version.proposals[0]`, and `pinned-manifests.json` (if present).
3. Verify all external `uses:` references in `.github/workflows/` are pinned to 40-character commit SHAs with trailing version comments.
4. Verify all new/edited files use **LF** line endings (zero `\r` bytes).
5. Run feature tests inside the repo's `.devcontainer` (if available), or provide the exact `devcontainer features test --features <id> ...` commands to run.
