# Administrator

**English** | [Deutsch](../de/administrator.md)

[Home](../../README.md) | [Overview](README.md) | [Operator](operator.md) | **Administrator** | [Developer](developer.md) | [Licenses](licenses.md)

This page describes how to run the image on a Linux server with Podman and systemd (Quadlet). The templates are in the
[deploy](../../deploy) folder.

- [Requirements](#requirements)
- [Installation](#installation)
- [API key](#api-key)
- [Access and reverse proxy](#access-and-reverse-proxy)
- [Settings](#settings)
- [Data](#data)
- [Tags](#tags)
- [Updates](#updates)
- [Trying it out](#trying-it-out)
- [Troubleshooting](#troubleshooting)
- [Known limitations](#known-limitations)

## Requirements

- Linux on x86_64 with Podman (Quadlet) and systemd
- Reverse proxy with TLS and WebSocket support, for example Caddy

The examples use `server.example.org` for the server, the subpath `/spx` and the image
`ghcr.io/open-streamserver/spx-gc:latest`.

## Installation

1. Create the directories. The data folder must belong to UID 1000, the user of the container:

   ```bash
   sudo install -d -m 0700 /srv/spx-gc /srv/spx-gc/secrets
   sudo install -d -m 0775 -o 1000 -g 0 /srv/spx-gc/data
   ```

2. Copy `deploy/spx-gc.env` to `/srv/spx-gc/spx-gc.env` and adjust it.
3. Copy `deploy/spx-gc.container` to `/etc/containers/systemd/spx-gc.container`.
4. Start: `sudo systemctl daemon-reload && sudo systemctl start spx-gc.service`
5. Set up the reverse proxy, see [Access and reverse proxy](#access-and-reverse-proxy).

On the first start, the container fills `/srv/spx-gc/data` with the included templates, the sample project and a
`config.json`.

## API key

On the first start, the Quadlet template creates a key for the control API in `/srv/spx-gc/secrets/apikey`. The file is kept.
At every start, a Podman secret is created from it and removed again on stop. The container reads it from
`/run/secrets/spx-apikey` (`SPX_APIKEY_FILE`).

Programs that use the API (Companion, scripts) need this key, see [Operator: Remote control](operator.md#remote-control). Show
it with `sudo cat /srv/spx-gc/secrets/apikey`. To change it, replace the file and restart the service.

**Without a key:** remove the lines `Secret=` and `Environment=SPX_APIKEY_FILE=…` in `[Container]` as well as `ExecStartPre=` and
`ExecStopPost=` in `[Service]`. Everyone who can reach port 5656 can then control SPX and write files through the API.

The key does not belong in the env file. `SPX_APIKEY` and `SPX_APIKEY_FILE` must not be set at the same time.

## Access and reverse proxy

The container publishes port 5656 only on `127.0.0.1`. The reverse proxy makes SPX reachable from outside, with TLS and a login.

In this setup SPX has no login of its own. **The reverse proxy must require one**, for example with `basic_auth` in Caddy or
the single sign-on of the server. Without it, everyone who knows the address can control the graphics.

### Below a subpath

With `SPX_BASE_PATH=/spx`, SPX accepts requests below `/spx/…` and removes the prefix itself. The reverse proxy therefore passes
`/spx/*` on **unchanged** and must not strip the prefix. The template is `deploy/spx-gc.caddyfile`; import it in the site block
of the server domain:

```caddyfile
server.example.org {
	import /etc/caddy/spx-gc.caddyfile
}
```

What the container does for requests that arrive with the prefix:

- Absolute paths to SPX routes and folders in delivered HTML, CSS and JavaScript files get the prefix (`"/css/…"` becomes
  `"/spx/css/…"`). This also applies to templates in `ASSETS`.
- socket.io (user interface and renderer) connects through `/spx/socket.io/`.
- Redirects and the path of the session cookie get the prefix, so the cookie does not collide with other applications on the
  same domain.

Without the prefix, SPX stays reachable below `/`, for example at `http://127.0.0.1:5656/renderer` on the server.

Paths that are only put together in the browser from data (for example an absolute image path such as `/media/picture.png`
stored in a rundown) arrive at the reverse proxy without the prefix. The included templates use relative paths and are not
affected. As a fallback, the reverse proxy can recognize such requests by the page they come from (Referer header):

```caddyfile
	@spx_without_prefix header_regexp Referer ^https?://[^/]+/spx/
	handle @spx_without_prefix {
		reverse_proxy 127.0.0.1:5656
	}
```

### With a hostname of its own

For `https://spx.example.org/`, leave `SPX_BASE_PATH` empty and forward everything:

```caddyfile
spx.example.org {
	reverse_proxy 127.0.0.1:5656
}
```

### Renderer and API on the server

The renderer page `/renderer` needs no login in SPX. OBS and other programs on the same server load it best directly at
`http://127.0.0.1:5656/renderer`, so they do not depend on the login of the reverse proxy. The same applies to Companion and
the API. If these programs run on another computer, enter an appropriate address instead of `127.0.0.1` at `PublishPort=` in
the Quadlet and keep the API key.

The example links on the API overview page `/api/v1/` show the internal address of the container (host name and port), as in
the original.

## Settings

Everything that is **not** set stays as it is in `config.json` and can be changed in the SPX user interface (**Einstellungen**).
A variable that is set wins **at every start**: changes to that value in the user interface are gone after a restart.

### Operation

| Variable | Default | Description |
|---|---|---|
| `SPX_PORT` | `5656` | Port SPX listens on in the container (IPv4 and IPv6). Always written to `config.json`. |
| `SPX_BASE_PATH` | – | Subpath at which SPX is reachable in addition to `/`, for example `/spx`. Letters, digits and `. _ ~ -` are allowed, also with several levels (`/graphics/spx`). See [Below a subpath](#below-a-subpath). |
| `TZ` | `UTC` | Time zone of the time stamps in the logs, for example `Europe/Berlin`. |
| `SPX_SEED` | `initial` | Filling `/data/ASSETS` with the included templates, plugins and sample graphics: `initial` = only if `ASSETS` is empty, `always` = add missing files at every start (existing files stay unchanged, so new templates arrive after an update), `never` = never. With `initial` and `always`, the sample project is created only if `DATAROOT` is empty. |
| `SPX_LOG_RETENTION_DAYS` | `14` | At the start, files in `/data/LOG` older than this many days are deleted. `0` = never delete. All messages also go to stdout and therefore to the journal. |

### SPX settings

| Variable | Default of a new `config.json` | Description |
|---|---|---|
| `SPX_LANGUAGE` | `german` | Language of the user interface: `german`, `english`, `dutch`, `finnish`, `japanese`, `portuguese`, `simplifiedChinese`, `swedish` (also with `.json`). An unknown value stops the start with a list of the available languages. |
| `SPX_HOSTNAME` | `SPX-<container host name>` | Display name of the SPX instance. |
| `SPX_LOGLEVEL` | `info` | `error`, `warn`, `info`, `verbose` or `debug`. |
| `SPX_RESOLUTION` | `HD` | Resolution of the renderer: `HD` (1920×1080), `4K` (3840×2160) or `AUTO` (adapts to the window). |
| `SPX_TEMPLATE_SOURCE` | `spx-ip-address` | Where CasparCG loads the templates from. Only needed for playout with CasparCG. A URL such as `http://spx-gc:5656` or `casparcg-template-path`. |
| `SPX_DISABLE_CONFIG_UI` | `false` | `true` locks the settings page of SPX (useful if everything comes from variables). |
| `SPX_CONFIG_JSON` | – | Any JSON object that is merged into `config.json` (deep merge, lists are replaced), for everything without a variable of its own, for example `{"osc":{"enable":true,"port":57121}}` or CasparCG servers in `casparcg.servers`. The variables above take precedence. |

### Login and API

SPX has a simple login of its own with one user. In a **new** `config.json` it is **off**, because access protection happens in
front of the container. The container reports this in the log at every start.

| Variable | Description |
|---|---|
| `SPX_USERNAME` | User name of the SPX login. Set to empty (`SPX_USERNAME=`), it explicitly switches the login off. Set and not empty, `SPX_PASSWORD` is required. |
| `SPX_PASSWORD` / `SPX_PASSWORD_FILE` | Password, or the path of a file that contains it (for example a Podman secret in `/run/secrets/`). Stored in `config.json` the same way SPX does it. |
| `SPX_APIKEY` / `SPX_APIKEY_FILE` | Key for the control API (`/api/v1/…`), see [API key](#api-key). Empty = API without a key. **Note:** if the SPX login is on, SPX rejects all API calls without a key. |

A variable and its `…_FILE` variant must not be set at the same time.

### Fixed by the container

These values are enforced at every start, even if they were changed in the user interface: `port` (from `SPX_PORT`),
`dataroot` = `/data/DATAROOT/`, `logfolder` = `/data/LOG/`, `launchBrowser` = off, `disableOpenFolderCommand` = on.

Saving on the settings page of SPX writes only the values that have a field there. API key and template source are kept by a
change in the image. Other values without a field (for example OSC, `disableConfigUI`) are missing afterwards until the next
restart; values set by a variable are restored at the start.

## Data

| Path in the container | On the server (template) | Contents |
|---|---|---|
| `/data/config.json` | `/srv/spx-gc/data/config.json` | SPX configuration. SPX overwrites it when settings are saved in the user interface. |
| `/data/ASSETS/` | `/srv/spx-gc/data/ASSETS/` | Templates (`templates/`), plugins, images, CSV and Excel data |
| `/data/DATAROOT/` | `/srv/spx-gc/data/DATAROOT/` | Projects with their rundowns |
| `/data/LOG/` | `/srv/spx-gc/data/LOG/` | Log files |

New templates are copied to `ASSETS/templates/<folder>/`. Afterwards they can be added to a project in SPX. The files must be
readable for UID 1000, for example: `sudo chown -R 1000:0 /srv/spx-gc/data/ASSETS/templates/<folder>`.

`/data` must be writable for the user of the container (UID 1000 by default). The image also runs with any other UID (Quadlet
`User=`), as long as `/data` is writable for it. `/data/ASSETS` can additionally be mounted as a volume of its own, for example
to share templates with other programs.

The image deliberately declares no `VOLUME`. Without a mounted `/data`, the data is lost when the container is removed.

For a backup, `/srv/spx-gc/data` is enough (and `/srv/spx-gc/secrets` for the API key).

## Tags

| Tag | Meaning |
|---|---|
| `latest` | Newest SPX-GC version |
| `1.4.1` | Exactly this SPX-GC version. Rebuilt when the base image or the recipe changes |
| `1.4` | Newest version of the 1.4 series |
| `dev` | Current development state of the SPX-GC default branch. Can be unfinished |
| `dev-8bb7ec4` | Development state of exactly this SPX-GC commit (first 7 characters) |

An image is only rebuilt if something has changed: a new SPX-GC version or commit, a new Node.js base image or a change to
this repository. Without changes, the digest stays the same and `podman auto-update` restarts nothing.

## Updates

- With `AutoUpdate=registry` in the Quadlet, `podman auto-update` picks up new images. The container restarts and the renderer
  is briefly empty. Schedule it outside broadcast times.
- Manually: `sudo podman auto-update`, or `sudo podman pull <image>` followed by a restart of the service.
- To pin a specific release, enter a version tag such as `1.4.1` instead of `latest` in the Quadlet.
- With `SPX_SEED=always`, new templates of a newer SPX version are added to `ASSETS` after an update.
- Show the components of an image with their versions:

  ```bash
  sudo podman run --rm --entrypoint cat ghcr.io/open-streamserver/spx-gc:latest /usr/share/doc/spx-gc/sources.tsv
  ```

- Every published image has a signed attestation. It proves which workflow and which commit the image was built from. It can be
  checked with the [GitHub CLI](https://cli.github.com/):

  ```bash
  gh attestation verify oci://ghcr.io/open-streamserver/spx-gc:latest --repo open-streamserver/spx-gc
  ```

## Trying it out

Without Quadlet and reverse proxy, for a first look on a local computer:

```bash
podman volume create spx-gc-data
podman run --rm -p 127.0.0.1:5656:5656 -e TZ=Europe/Berlin -v spx-gc-data:/data \
  ghcr.io/open-streamserver/spx-gc:latest
```

Then open `http://localhost:5656/` (user interface) and `http://localhost:5656/renderer` (playout).

## Troubleshooting

All messages are in the journal: `journalctl -u spx-gc.service`. Messages of the start script begin with `[spx-entrypoint]`.

| Message or observation | Meaning and remedy |
|---|---|
| `/data is not writable for UID …` | The data folder belongs to another user: `sudo chown 1000:0 /srv/spx-gc/data` |
| `/data does not exist` | `Volume=` is missing in the Quadlet |
| `… and …_FILE are both set` | A value is set both in the env file and as a secret. Remove one of them |
| `SPX_LANGUAGE=… does not exist` | Unknown language, the message lists the available ones |
| `SPX_BASE_PATH=… is invalid` | Only letters, digits and `. _ ~ -` are allowed, for example `/spx` |
| `… is not a valid SPX configuration` | `config.json` is damaged. Repair or delete it, a new one is created at the next start |
| `SPX login is on, but no API key is set` | With `SPX_USERNAME`, the API needs `SPX_APIKEY` as well |
| The page loads without styles, or links lead to the wrong address | The reverse proxy strips the prefix (`handle_path` instead of `handle`), or `SPX_BASE_PATH` does not match the path |
| The user interface loads, but does not react, or the renderer stays empty | The reverse proxy does not pass WebSockets through |
| API calls answer with `{"error": …}` | The API key is missing or wrong |
| `executeScript` answers with HTTP 403 | Intended, the command is disabled in this image |

## Known limitations

- The optional npm package `serialport` is not included. OSC over a serial port is therefore not available; OSC over the
  network works.
- Opening a folder on the server from the user interface is disabled, it would have no effect in a container.
- SPX does not show notes on new versions, because this code was removed together with the data transfer to the manufacturer.
- The patches fit SPX-GC v.1.4.1 and newer. Older versions cannot be built.
