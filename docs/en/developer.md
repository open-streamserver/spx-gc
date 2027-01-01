# Developer

**English** | [Deutsch](../de/developer.md)

[Home](../../README.md) | [Overview](README.md) | [Operator](operator.md) | [Administrator](administrator.md) | **Developer** | [Licenses](licenses.md)

This page is for everyone who maintains the repository, has the image built or adapts the changes to SPX-GC. Code comments and
build messages are in English.

- [Repository layout](#repository-layout)
- [Setup on GitHub](#setup-on-github)
- [How a build works](#how-a-build-works)
- [Changes to SPX-GC](#changes-to-spx-gc)
- [Adapting a patch](#adapting-a-patch)
- [Tests during the build](#tests-during-the-build)
- [Building locally](#building-locally)
- [Interpreting build errors](#interpreting-build-errors)
- [Maintaining the documentation](#maintaining-the-documentation)

## Repository layout

The repository contains no copy of SPX-GC, only the recipe: the source code is fetched at every build, the changes are applied
as patches and additional files.

| Path | Contents |
|---|---|
| `Dockerfile` | Build stages on `node:lts-alpine` |
| `.github/workflows/build.yml` | Mirrors SPX-GC, checks for updates, builds, tests, publishes |
| `.github/dependabot.yml` | Suggests updates for the actions used in the workflow |
| `patches/*.patch` | Changes to original files of SPX-GC, applied in name order |
| `overlay/` | Additional files, copied into the source code before the patches |
| `overlay/routes/spx-gc-extras.js` | Restored API endpoints, API overview page, `/register` redirect |
| `overlay/utils/spx-base-path.js` | Operation below a subpath (`SPX_BASE_PATH`) |
| `rootfs/usr/local/bin/spx-entrypoint` | Prepares `/data` and `config.json`, then starts SPX |
| `rootfs/usr/local/bin/spx-healthcheck` | Health check: process running and port listening |
| `scripts/mirror-upstream.sh` | Mirrors the version tags and the default branch of SPX-GC into this repository |
| `scripts/resolve-source.sh` | Determines the SPX-GC state and the tags of a channel |
| `scripts/fetch-source.sh` | Extracts an SPX-GC state to `src/`, copies `overlay/` and applies `patches/` |
| `scripts/write-sources.sh` | Writes `sources.tsv` in the image |
| `scripts/test-image.sh` | Tests the finished image |
| `deploy/` | Templates for Quadlet, env file and Caddy |
| `licenses/SPX-GC.txt` | License of SPX-GC |

`src/` and `source.env` are created by `fetch-source.sh` and are not part of the repository.

## Setup on GitHub

No secrets are needed: the workflow signs in with the automatically provided `GITHUB_TOKEN`.

1. Push the repository to GitHub. The first push to `main` starts the workflow **Build images**.
2. After the first successful run, make the package public: main page of the organization → **Packages** → `spx-gc` →
   **Package settings** → **Change visibility** → **Public**.

The image name follows the repository: `ghcr.io/<owner>/<repository>`.

GitHub disables scheduled workflows in public repositories after 60 days without repository activity. They can be re-enabled on
the **Actions** tab.

## How a build works

The workflow **Build images** runs

- on changes to the build files in the `main` branch,
- on pull requests that change these files (built and tested, but never published),
- every day at 04:41 UTC,
- when started manually.

**Job "Mirror SPX-GC"** (not for pull requests) copies every version tag of SPX-GC as tag `upstream/<tag>` (for example
`upstream/v.1.4.1`) and the default branch as branch `upstream/<branch>` into this repository. Mirrored tags are never
overwritten. If the author moves a tag afterwards, there is only a warning. The branch follows the upstream state. The builds
take the source code from these mirrored states, so every published image can be reproduced even if SPX-GC changes or
disappears.

**Jobs "release" and "dev"** are independent of each other. If one fails, the other is still published. Each does the following:

1. Determine the SPX-GC state (`scripts/resolve-source.sh`) and the digest of `node:lts-alpine`.

   | Channel | SPX-GC state | Tags |
   |---|---|---|
   | `release` | Newest version tag | `<version>`, `<minor>` if it is the newest of its series, `latest` if it is the newest tag |
   | `dev` | Current commit of the default branch | `dev`, `dev-<commit>` |

2. Compare these values and a checksum of the recipe with the labels of the published image (`latest` or the version tag for
   `release`, `dev` for `dev`). If nothing has changed, the job ends here and the digest stays the same.
3. Fetch and patch the source code (`scripts/fetch-source.sh`). Pull requests take it directly from SPX-GC.
4. Build the image with exactly the checked base image and run the [tests](#tests-during-the-build).
5. Publish the image with its tags and create a signed attestation.

Inputs for a manual start:

| Input | Meaning |
|---|---|
| `rebuild` | `release`, `dev` or `both`: build even if nothing has changed |
| `upstream_tag` | Only `release`: build this SPX-GC tag instead of the newest one, for example `v.1.4.1`. An older tag gets only its version tags, `latest` stays unchanged |

If a patch no longer fits after an SPX-GC update, the affected channel stops with a reference to the patch file. An unpatched
image is never published, and the other channel is not affected.

### Labels

| Label | Content |
|---|---|
| `org.opencontainers.image.base.name` | Base image (`docker.io/library/node:lts-alpine`) |
| `org.opencontainers.image.base.digest` | Digest of the base image |
| `org.opencontainers.image.revision` | Commit of this repository the image was built from |
| `org.opencontainers.image.created` | Build time |
| `org.opencontainers.image.version` | SPX-GC version (`1.4.1`) or `dev-<commit>` |
| `io.github.open-streamserver.channel` | `release` or `dev` |
| `io.github.open-streamserver.spx-gc.ref` | SPX-GC tag or branch |
| `io.github.open-streamserver.spx-gc.commit` | SPX-GC commit |
| `io.github.open-streamserver.recipe.sha256` | Checksum of the files the image is built from |

```bash
skopeo inspect --config docker://ghcr.io/open-streamserver/spx-gc:latest | jq .config.Labels
```

## Changes to SPX-GC

Every change is a patch in `patches/` or a file in `overlay/`. Both are also included in the image in
`/usr/share/doc/spx-gc/changes/`. The text before `diff --git` in each patch explains what it does.

| Patch | Change |
|---|---|
| `0001-include-extra-routes.patch` | Includes `overlay/routes/spx-gc-extras.js` in `server.js` before the original routes, so its routes take precedence |
| `0002-home-page-without-promotion.patch` | Home page without the promotional image `welcome-splash-tiers.png`, its link and the note "Questions or comments?" |
| `0003-no-registration-links.patch` | Header and footer without "Register for free…" and "Register" |
| `0004-keep-settings-on-save.patch` | Saving the settings keeps API key and template source |
| `0005-remove-telemetry.patch` | Removes all code that sends data to the manufacturer |
| `0006-api-docs-without-license-notes.patch` | Prepares the API overview page with `fixApiDocs()` |
| `0007-base-path.patch` | Includes `overlay/utils/spx-base-path.js` as the first middleware and in front of socket.io |

### Complete control API

From SPX-GC v.1.4.1 on, several endpoints of the control API only answer with HTTP 501 ("not available in SPX Solo"), their code
is removed in the original. In v.1.3.0 they were fully included under the same MIT License. `overlay/routes/spx-gc-extras.js`
contains these implementations again:

| Endpoint | Purpose |
|---|---|
| `GET /api/v1/item/play/:id`, `/item/continue/:id`, `/item/stop/:id` | Play, continue or stop an entry of the open rundown by ID |
| `GET /api/v1/controlRundownItemByID` | Control an entry of any rundown by file and ID |
| `POST /api/v1/directplayout` | Play a template directly, without a rundown |
| `GET /api/v1/invokeTemplateFunction` | Call a function in a running template |
| `GET /api/v1/invokeExtensionFunction` | Call a function of an extension in the controller |
| `GET /api/v1/getprojects`, `/allrundowns`, `/getrundowns`, `/gettemplates` | Query projects, rundowns and templates |
| `GET /api/v1/getlayerstate` | Query the occupied layers in the controller |
| `GET /api/v1/rundown/get` | The open rundown as JSON |
| `GET`, `POST /api/v1/rundown/json` | Read a rundown as JSON, or create or overwrite it |
| `GET /api/v1/getFileList` | List the files of a folder in `ASSETS` |
| `POST /api/v1/saveCustomJSON` | Create or overwrite a JSON file in `ASSETS/json` |

Differences from v.1.3.0:

- Paths in requests are restricted to their base folder (`ASSETS` or `DATAROOT`), `../` leads to HTTP 400.
- `POST /rundown/json` writes to the configured `DATAROOT` (`/data/DATAROOT`).
- `GET /api/v1/executeScript` stays disabled (HTTP 403), because it would start programs on the server.

The API overview page `/api/v1/` contains no notes on commercial SPX versions and no locks at the restored endpoints. Only
`executeScript` keeps the lock and gets a note that it is disabled for security reasons. The option `updateRundownItem` of
`directplayout` is not part of the implementation from v.1.3.0 and is removed from the description.

### No data transfer to the manufacturer

The original sends data to `smartpx.fi` on its own:

- When the home page is opened, the browser asks for update and promotion notes and transmits the SPX version, operating
  system, number of projects and rundowns and the SPX host name.
- The user interface counts page views and commands and sends them once a day to the SPX server, which forwards them over HTTP
  to `smartpx.fi` (additionally with an identifier derived from the MAC address).
- The registration sends the form data to an external form service.

This code is removed from the image: the query of the home page, the counting in the browser, the server endpoint
`/api/heartbeat`, the collecting functions in the server and the registration page and form.

After patching, `scripts/fetch-source.sh` searches the whole source code for the known destinations (`smartpx.fi`,
`messageservice`, `spx-formbot`, `/api/heartbeat`). If one is still found after an SPX-GC update, the build stops instead of
publishing an image with telemetry.

### Operation below a subpath

`overlay/utils/spx-base-path.js` removes the prefix from incoming requests (also for WebSocket upgrades) before Express and
socket.io see them. For requests that came with the prefix, it adds the prefix to absolute paths in HTML, CSS and JavaScript
responses, to redirects and to the cookie path, and it makes the socket.io client connect through the prefix. Without
`SPX_BASE_PATH` it has no effect.

## Adapting a patch

If a build stops with a message that a patch does not fit SPX-GC, the patched place in the original has changed. Regenerate the
patch (example: patch 0002, new tag `v.1.5.0`):

```bash
git clone https://github.com/TuomoKu/SPX-GC.git /tmp/spx-upstream
cd /tmp/spx-upstream
git checkout v.1.5.0

# Make the change by hand, the description at the top of the patch file says what it does
nano views/view-home.handlebars

# Keep the description (everything before "diff --git") and append the new diff
P=/path/to/spx-gc/patches/0002-home-page-without-promotion.patch
sed '/^diff --git/,$d' "$P" > /tmp/new.patch
git diff >> /tmp/new.patch
mv /tmp/new.patch "$P"
```

Then check with `bash scripts/fetch-source.sh tag v.1.5.0 https://github.com/TuomoKu/SPX-GC.git` that all patches fit, and
commit the patch file. The patches must fit both the newest version tag and the default branch (`branch master`).

## Tests during the build

`scripts/test-image.sh` starts the finished image with `SPX_BASE_PATH=/spx` and checks over HTTP, before anything is published:

- the container runs as a user other than root, the health check reports healthy, `config.json` and the sample project exist
- user interface, renderer and socket.io work below `/spx/` and the links carry the prefix, and `/` still works
- the restored API endpoints answer, paths outside `DATAROOT` are rejected and `executeScript` answers with 403
- the API overview page has no notes on commercial versions and marks `executeScript` as disabled
- the home page has no promotion and no registration link, and the program files contain no telemetry destinations
- license texts and `sources.tsv` are present

If a check fails, the script shows the end of the container log.

## Building locally

Requirements: git, bash, jq, Docker or Podman. On Windows, use WSL and check out the repository there.

```bash
# SPX-GC directly from GitHub: a version ...
bash scripts/fetch-source.sh tag v.1.4.1 https://github.com/TuomoKu/SPX-GC.git
# ... or the development state
bash scripts/fetch-source.sh branch master https://github.com/TuomoKu/SPX-GC.git

docker build -t candidate:latest .
bash scripts/test-image.sh candidate:latest
```

Without the address, `fetch-source.sh` takes the mirrored state from this repository (`origin`).

Which SPX-GC state a channel would build:

```bash
CHANNEL=release UPSTREAM_REPO=https://github.com/TuomoKu/SPX-GC.git bash scripts/resolve-source.sh
```

## Interpreting build errors

| Step or message | Meaning and remedy |
|---|---|
| **Mirror SPX-GC**: push rejected | The job needs `contents: write`. Check that the workflow file was not changed |
| **Mirror SPX-GC**: `refusing to allow a GitHub App to create or update workflow` | SPX-GC now contains files in `.github/workflows/`. The `GITHUB_TOKEN` may not push them. Remove the mirror of the affected ref from the job, or push it once by hand with a personal token |
| **Check scripts** | shellcheck or `node --check` found an error in a script |
| `… does not fit SPX-GC …` | A patch no longer fits, see [Adapting a patch](#adapting-a-patch) |
| `telemetry code left after patching` | A new SPX-GC version contains new code that sends data. Extend `0005-remove-telemetry.patch` |
| `… points to …, expected …` | The mirrored state differs from the checked one, for example because the branch moved in between. Start the workflow again |
| `no source address for the components above` | `write-sources.sh` found a component without a source address |
| A check of `test-image.sh` fails | The image does not behave as expected. The container log follows the checks |
| **Push**: failed after three attempts | Temporary problem of the registry. Start the workflow again |

## Maintaining the documentation

- Every page exists in `docs/de` and `docs/en` with the same file name. Changes belong in both versions.
- Links stay within one language. Only the first line of each page leads to the other language.
- New settings go into `deploy/spx-gc.env` and into the tables on the Administrator page.
