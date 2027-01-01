# Documentation

**English** | [Deutsch](../de/README.md)

[Home](../../README.md) | **Overview** | [Operator](operator.md) | [Administrator](administrator.md) | [Developer](developer.md) | [Licenses](licenses.md)

The documentation is divided by role:

| Page | For | Contents |
|---|---|---|
| [Operator](operator.md) | People who work with SPX in the browser | User interface, renderer in OBS, remote control, differences from the original |
| [Administrator](administrator.md) | People who run the container on a server | Installation, reverse proxy, subpath, settings, data, updates, troubleshooting |
| [Developer](developer.md) | People who maintain the repository and build the image | Structure, workflow, patches, tests, local build |
| [Licenses](licenses.md) | People who use or redistribute the image | Licenses, source code, changes, trademarks |

## Contents of the image

SPX Graphics Controller ([TuomoKu/SPX-GC](https://github.com/TuomoKu/SPX-GC)) controls HTML graphics such as lower thirds,
tickers and logos. It plays them out on a renderer page that OBS, vMix, CasparCG or a browser loads.

The image is published at `ghcr.io/open-streamserver/spx-gc` and can be pulled without signing in. It is built for
`linux/amd64`.

| Component | Details |
|---|---|
| SPX-GC | Open source edition (MIT License), newest version tag or current development state, see [Tags](administrator.md#tags) |
| Base | `node:lts-alpine`, always the current Node.js LTS version |
| User | UID 1000, group 0. Runs with any other UID as well |
| Port | `5656/tcp` (HTTP and WebSocket) |
| Data | `/data`, one volume for configuration, templates, projects and logs |
| User interface | German by default, can be changed with `SPX_LANGUAGE` |

Changes compared to the original SPX-GC:

- **Complete control API:** the endpoints that answer with "not available in SPX Solo" from v.1.4.1 on are restored from
  v.1.3.0. Only `executeScript` stays disabled, because it would start programs on the server.
- **No data transfer to the manufacturer:** the code for update and promotion queries, usage statistics and registration is
  removed from the image, not just switched off.
- **No promotion and no registration** in the user interface.
- **Operation below a subpath** such as `https://example.org/spx/` with `SPX_BASE_PATH`.
- **Configuration through environment variables** and secrets, see [Administrator: Settings](administrator.md#settings).

All changes are listed in [Developer: Changes to SPX-GC](developer.md#changes-to-spx-gc).
