# AGENTS.md

Guidelines for coding agents working in this repository. For user-facing usage and setup, see `README.md`.

## Repository Layout

- `src/<feature>/` — Standalone Dev Container Features (`antigravity-cli`, `squad-cli`, `uv`). Each contains `devcontainer-feature.json` and `install.sh` (plus `pinned-manifests.json` for `antigravity-cli` and `uv`).
- `test/<feature>/` and `test/_global/` — `devcontainer features test` verification scripts and scenario definitions.
- `.github/workflows/`:
  - `test.yaml` — PR and reusable test suite (Debian Bookworm, Ubuntu Noble, Alpine, and global scenarios).
  - `release.yaml` — Runs `test.yaml` and publishes `./src` to GHCR via `devcontainers/action` (with `contents: write` so the action pushes its built-in `feature_<id>_<version>` Git tags).
  - `check-upstream.yml` — Checks upstream CLI releases (`google-antigravity/antigravity-cli` and `astral-sh/uv` GitHub Releases via `gh api`, and `@bradygaster/squad-cli` on npm) with a 7-day release cooldown and opens/updates bump PRs.
- `.github/dependabot.yml` — Runs weekly (Sundays `09:21 UTC`, 7-day cooldown) to open PRs updating commit-SHA-pinned GitHub Actions in `.github/workflows/`.

## Core Invariants

1. **1:1 Upstream Versioning**
   - Each feature's `.version`, `.options.version.default`, and `.options.version.proposals` (`[<version>, "latest"]`) in `src/<feature>/devcontainer-feature.json` must match its upstream CLI version 1:1.
   - For `antigravity-cli` and `uv`, `src/<feature>/pinned-manifests.json` **must stay strictly in sync** with `devcontainer-feature.json` and include `url` + checksum (`sha256`, or legacy `sha512` for `antigravity-cli`) for all four targets: `linux_amd64`, `linux_arm64`, `linux_amd64_musl`, and `linux_arm64_musl`.
   - For `squad-cli`, preserve the Node.js `>= 22.5.0` precondition check and `installsAfter: ["ghcr.io/devcontainers/features/node"]`.

2. **Minimal Base Image Compatibility (`install.sh`)**
   - Keep `install.sh` scripts compatible with minimal Linux containers (`apt-get`, `apk`, `dnf`, `microdnf` for `antigravity-cli` and `uv`).
   - Do **not** introduce a `jq` dependency in `src/antigravity-cli/install.sh` or `src/uv/install.sh` — they intentionally use `awk`/`sed` so minimal images do not need `jq` installed.
   - Always verify checksums (`sha256sum` or `sha512sum`) when installing from `pinned-manifests.json`, and verify the installed CLI version (`agy --version` / `squad --version` / `uv --version`) when a specific version is requested.

3. **Line Endings & File Modes (Windows Authoring)**
   - Keep **LF** line endings in all scripts, JSON, YAML, and Markdown files (enforced by `.gitattributes`). Never introduce CRLF into `.sh` files.
   - Because Windows commits may store `100644`, CI (`test.yaml` and `release.yaml`) runs `chmod +x` on `src/*/install.sh` and `test/*/*.sh` — keep those steps intact when editing workflows.

4. **Publishing & Tagging Rules**
   - Do **not** commit a `devcontainer-collection.json` file; `devcontainers/action` generates and publishes it as the unversioned `devcontainer-features:latest` GHCR package.
   - Do **not** create repo-wide Git version tags; `release.yaml` relies on `devcontainers/action`'s built-in repo tagging (`feature_<id>_<version>`) whenever a new feature version is published (keep `contents: write` on the `publish` job).
   - When adding a new feature under `src/<new-feature>/`, also add tests under `test/<new-feature>/`, update the test matrix in `.github/workflows/test.yaml`, and update `test/_global/scenarios.json` if it interacts with the other features.

5. **Workflow Supply-Chain Hardening**
   - Pin every external `uses:` action in `.github/workflows/*.yml` to a **full 40-character commit SHA** with a trailing version comment (e.g., `# v7.0.1`) so Dependabot can maintain them; never add unpinned mutable tags.
   - Prefer `gh api` (with `GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}`) over raw `curl` when calling the GitHub REST API from workflows.
   - Keep the 7-day release cooldown (with `skip_cooldown` manual override) on automated upstream checks in `check-upstream.yml`.

## Validation

- Do not assume Node.js, `@devcontainers/cli`, or Docker are installed on the host machine. Run feature tests inside the repo's `.devcontainer/devcontainer.json` (which provides Node 22, `@devcontainers/cli`, and Docker-in-Docker):
  ```bash
  devcontainer features test --features antigravity-cli --base-image mcr.microsoft.com/devcontainers/base:bookworm --skip-scenarios --skip-duplicated .
  devcontainer features test --features antigravity-cli --base-image mcr.microsoft.com/devcontainers/base:ubuntu --skip-scenarios --skip-duplicated .
  devcontainer features test --features squad-cli --base-image mcr.microsoft.com/devcontainers/javascript-node:22-bookworm --skip-duplicated .
  devcontainer features test --features uv --base-image mcr.microsoft.com/devcontainers/base:bookworm --skip-scenarios --skip-duplicated .
  devcontainer features test --features uv --base-image mcr.microsoft.com/devcontainers/base:ubuntu --skip-scenarios --skip-duplicated .
  devcontainer features test --features uv --base-image mcr.microsoft.com/devcontainers/base:alpine --skip-scenarios --skip-duplicated .
  devcontainer features test --global-scenarios-only .
  ```
- When changing workflows or scripts without running container tests locally, verify JSON syntax, shell syntax, and LF line endings before finishing.
