# Dev Container Features: Antigravity CLI, Squad CLI & uv

This repository maintains, validates, and publishes three standalone [Dev Container Features](https://containers.dev/implementors/features/) whose versions track their upstream CLIs 1:1:

| Feature | Source | Upstream CLI | Description |
| :--- | :--- | :--- | :--- |
| `antigravity-cli` | [`src/antigravity-cli`](src/antigravity-cli) | Google Antigravity CLI (`agy`) | Installs `agy` into `/usr/local/bin` (checksum-verified against `pinned-manifests.json`) plus optional Linux keyring utilities (`dbus-x11`, `libsecret-tools`). |
| `squad-cli` | [`src/squad-cli`](src/squad-cli) | [`@bradygaster/squad-cli`](https://www.npmjs.com/package/@bradygaster/squad-cli) | Installs `@bradygaster/squad-cli` (`squad`) globally via `npm` (requires Node.js ≥ 22.5.0). |
| `uv` | [`src/uv`](src/uv) | [`astral-sh/uv`](https://github.com/astral-sh/uv) | Installs `uv` and `uvx` into `/usr/local/bin` (SHA-256 verified against `pinned-manifests.json`; no preinstalled Python required). |

---

## Using Published Features

Each feature is published independently to GitHub Container Registry (`ghcr.io`) with tags matching its upstream CLI version (`:<major>.<minor>.<patch>`, `:<major>.<minor>`, `:<major>`, and `:latest`).

You can layer these features onto **any standard Dev Container base image** (Node, Java, Python, .NET, Go, `base:ubuntu`, etc.):

- **`antigravity-cli`** works standalone on Debian, Ubuntu, Alpine, RHEL/Fedora, and other minimal Linux images.
- **`squad-cli`** requires Node.js ≥ 22.5.0. If your base image does not already include Node 22+, add `"ghcr.io/devcontainers/features/node:1": { "version": "22" }`—`squad-cli` declares `installsAfter` on `node` so installation order is handled automatically.
- **`uv`** works standalone on Debian, Ubuntu, Alpine, RHEL/Fedora, and other minimal Linux images—no preinstalled Python is required.

### Example: Node.js Base Image

```json
{
  "image": "mcr.microsoft.com/devcontainers/javascript-node:22-bookworm",
  "features": {
    "ghcr.io/devcontainers/features/github-cli:1": {},
    "ghcr.io/devcontainers/features/copilot-cli:1": {},
    "ghcr.io/mvisosky/devcontainer-features/antigravity-cli:1": {},
    "ghcr.io/mvisosky/devcontainer-features/squad-cli:2": {},
    "ghcr.io/mvisosky/devcontainer-features/uv:0": {}
  }
}
```

### Example: Non-Node Base Image (Java 25 with Maven)

A complete `.devcontainer/devcontainer.json` starting from the official Java 25 image, adding Maven and Node 22 alongside these features:

```json
{
  "name": "Java 25 (Maven)",
  "image": "mcr.microsoft.com/devcontainers/java:25-bookworm",
  "features": {
    "ghcr.io/devcontainers/features/java:1": {
      "version": "none",
      "installMaven": true,
      "installGradle": false
    },
    "ghcr.io/devcontainers/features/node:1": {
      "version": "22"
    },
    "ghcr.io/devcontainers/features/github-cli:1": {},
    "ghcr.io/devcontainers/features/copilot-cli:1": {},
    "ghcr.io/mvisosky/devcontainer-features/antigravity-cli:1": {},
    "ghcr.io/mvisosky/devcontainer-features/squad-cli:2": {}
  },
  "customizations": {
    "vscode": {
      "extensions": [
        "vscjava.vscode-java-pack"
      ]
    }
  }
}
```

### Updating a Consuming Repo

- **Tracking a major tag** (e.g., `antigravity-cli:1`, `squad-cli:2`, `uv:0`): No file edits needed—run **Dev Containers: Rebuild Without Cache** in VS Code to pull the newly published tag.
- **Pinned to an exact tag** (e.g., `antigravity-cli:1.5.28`, `squad-cli:2.0.0`, `uv:0.14.0`): Bump the tag in that repo's `devcontainer.json` and rebuild the container.
- **Always tracking upstream latest at build time**: Pass `{ "version": "latest" }` as the feature option and rebuild without cache.

---

## PR-Gated GitOps Release Flow

Git is the single source of truth for all features. Nothing is published to `ghcr.io` until its version bump PR is reviewed and merged into `main`:

```mermaid
flowchart LR
    SCHED["Weekly Schedule / Manual Check<br/>(check-upstream.yml)"] -->|New upstream CLI found| PR["Open / Update Bump PR<br/>(bump/antigravity-cli, bump/squad-cli, or bump/uv)"]
    PR -->|PR check| TEST1["Test Features<br/>(test.yaml: Bookworm + Ubuntu + Alpine)"]
    TEST1 -->|Human review and merge| MERGE["Push to main"]
    MERGE --> REL["Release Features<br/>(release.yaml: test + devcontainers/action)"]
    REL --> PUB["Publish Collection to GHCR<br/>(skips unchanged versions)"]
```

### Workflows

This repository follows the [`devcontainers/feature-starter`](https://github.com/devcontainers/feature-starter) workflow pattern (`test.yaml` + `release.yaml`), plus one lightweight upstream version checker:

- [`.github/workflows/test.yaml`](.github/workflows/test.yaml)
  - Runs on every pull request (and is reused by `release.yaml` via `workflow_call`).
  - Tests `antigravity-cli` on Debian Bookworm & Ubuntu Noble, `squad-cli` on Bookworm (Node 22) & Ubuntu Noble (`node:1` feature scenario), `uv` on Debian Bookworm, Ubuntu Noble & Alpine, and the combined `test/_global/scenarios.json` suite (`antigravity-cli` + `squad-cli` + `uv` + `github-cli` + `copilot-cli` + `squad init --client antigravity,copilot`).
  - Detects changed paths (`src/`, `test/`, `.github/workflows/test.yaml`) so docs-only PRs skip container tests, and reports a single **`Test Features Gate`** summary check suitable for branch protection / rulesets.
- [`.github/workflows/release.yaml`](.github/workflows/release.yaml)
  - Runs on pushes to `main`/`master` touching `src/**` (or manual dispatch).
  - Runs `test.yaml`, publishes `./src` as a single collection using the official [`devcontainers/action`](https://github.com/devcontainers/action) (keeping `devcontainer-collection.json` complete and automatically skipping whichever feature version is already in GHCR), and relies on `devcontainers/action`'s built-in repo tagging (`feature_<id>_<version>`, e.g. `feature_antigravity-cli_1.5.28`, `feature_uv_0.14.0`) whenever a new feature version is published.
- [`.github/workflows/check-upstream.yml`](.github/workflows/check-upstream.yml)
  - Runs weekly on Sundays at `06:17 UTC` (or manual dispatch, optionally targeting one feature, a specific `antigravity_version` / `squad_version` / `uv_version`, or setting `skip_cooldown: true`).
  - Polls [`google-antigravity/antigravity-cli`](https://github.com/google-antigravity/antigravity-cli/releases) and [`astral-sh/uv`](https://github.com/astral-sh/uv/releases) GitHub Releases (via `gh api`) and the `@bradygaster/squad-cli` npm packument, selecting the newest stable release at least **7 days old** (to avoid both supply-chain fast-burn exploits and rapid-release starvation).
  - Updates `src/<feature>/devcontainer-feature.json` (and `pinned-manifests.json` with GitHub Release SHA-256 digests for `antigravity-cli` and `uv`), and opens/updates a bump PR (`bump/antigravity-cli`, `bump/squad-cli`, or `bump/uv`).
- [`.github/dependabot.yml`](.github/dependabot.yml)
  - Runs weekly (Sundays at `09:21 UTC`) to open PRs updating the commit-SHA-pinned GitHub Actions across `.github/workflows/` after a 7-day release cooldown.

---

## One-Time GitHub Repository Setup

1. **Allow GitHub Actions to open pull requests** *(required for `check-upstream.yml`)*:
   - Go to **Settings → Actions → General → Workflow permissions**.
   - Enable **Allow GitHub Actions to create and approve pull requests** and save.
2. **Recommended: Require `Test Features Gate` before merging to `main`**:
   - Go to **Settings → Rules → Rulesets** (or **Settings → Branches**), target `main`, enable **Require status checks to pass**, and add **`Test Features Gate`** *(unprefixed — do not select `test / Test Features Gate` from `release.yaml`)*.
   - Leave the bypass list empty (or disallow admin bypass) if you want GitHub to prevent merging PRs before checks finish.
3. **Recommended: Trigger PR checks automatically on bot-opened PRs**:
   - Pull requests created with the default `GITHUB_TOKEN` do not trigger `on: pull_request` workflows (`release.yaml` still runs `test.yaml` before publishing on merge).
   - To run `test.yaml` automatically on bump PRs before merging, create a fine-grained PAT or GitHub App token with `Contents: Read and write` and `Pull requests: Read and write`, and save it as a repository secret named **`PR_AUTOMATION_TOKEN`**.
4. **Optional: Enforce commit-SHA action pinning**:
   - Go to **Settings → Actions → General** and enable **Require actions to be pinned to a full-length commit SHA** so GitHub rejects any unpinned action reference.
5. **Optional: Make published GHCR packages public**:
   - After the first publish to `ghcr.io`, open each package under your GitHub account/org **Packages → Package settings → Change visibility** if external/public repos need unauthenticated access.

---

## Running Workflows Manually

From the GitHub **Actions** tab:

- **Check Upstream CLI Versions** (`check-upstream.yml`) — Immediately check `all`, `antigravity-cli`, `squad-cli`, or `uv` (with optional `antigravity_version`, `squad_version`, `uv_version`, and `skip_cooldown`) and open/update a bump PR if eligible.
- **Test Features** (`test.yaml`) — Run the full Bookworm + Ubuntu Noble test matrix on demand.
- **Release Features** (`release.yaml`) — Test and publish all features in `./src` whose committed versions are not yet in GHCR (useful for the initial publish).

---

## Validating Features Locally in the Test Dev Container

You do not need Node.js installed on your host machine. Open this repository in VS Code and run **Dev Containers: Reopen in Container** (`.devcontainer/devcontainer.json` provides Node 22, `@devcontainers/cli`, and Docker-in-Docker).

Inside the test Dev Container terminal:

```bash
# Test antigravity-cli on Debian Bookworm and Ubuntu Noble
devcontainer features test \
  --features antigravity-cli \
  --base-image mcr.microsoft.com/devcontainers/base:bookworm \
  --skip-scenarios \
  --skip-duplicated \
  .

devcontainer features test \
  --features antigravity-cli \
  --base-image mcr.microsoft.com/devcontainers/base:ubuntu \
  --skip-scenarios \
  --skip-duplicated \
  .

# Test squad-cli on Debian Bookworm (Node 22 image) + Ubuntu Noble (via Node 22 feature scenario)
devcontainer features test \
  --features squad-cli \
  --base-image mcr.microsoft.com/devcontainers/javascript-node:22-bookworm \
  --skip-duplicated \
  .

# Test uv on Debian Bookworm, Ubuntu Noble, and Alpine
devcontainer features test \
  --features uv \
  --base-image mcr.microsoft.com/devcontainers/base:bookworm \
  --skip-scenarios \
  --skip-duplicated \
  .

devcontainer features test \
  --features uv \
  --base-image mcr.microsoft.com/devcontainers/base:ubuntu \
  --skip-scenarios \
  --skip-duplicated \
  .

devcontainer features test \
  --features uv \
  --base-image mcr.microsoft.com/devcontainers/base:alpine \
  --skip-scenarios \
  --skip-duplicated \
  .

# Test all features together on Bookworm and Ubuntu Noble (plus github-cli, copilot-cli, and squad init)
devcontainer features test --global-scenarios-only .
```
