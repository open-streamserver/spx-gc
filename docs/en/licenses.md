# Licenses

**English** | [Deutsch](../de/licenses.md)

[Home](../../README.md) | [Overview](README.md) | [Operator](operator.md) | [Administrator](administrator.md) | [Developer](developer.md) | **Licenses**

## Files of this repository

The Dockerfile, scripts, patches, additional code in `overlay/`, workflows and documentation are licensed under the
[MIT License](../../LICENSE).

`overlay/routes/spx-gc-extras.js` contains code taken from SPX-GC v.1.3.0. This code keeps the license of SPX-GC, see below.

## Programs in the image

The image is a collection of independent programs. Each program keeps its own license, the MIT License of this repository does
not apply to them. The most important ones:

| Component | License |
|---|---|
| SPX Graphics Controller (SPX-GC) | MIT, Copyright (c) 2020- Tuomo Kulomaa, see [licenses/SPX-GC.txt](../../licenses/SPX-GC.txt) |
| Node.js | MIT, bundled libraries under other licenses such as BSD, ISC and Apache-2.0 |
| npm packages of SPX-GC (Express, socket.io, Handlebars and others) | Mostly MIT, some ISC, BSD and Apache-2.0 |
| npm from the base image | Artistic-2.0, bundled packages under other licenses |
| musl | MIT |
| BusyBox | GPL-2.0-only |
| Bash | GPL-3.0-or-later |
| jq | MIT |
| tini | MIT |
| tzdata | Public domain |
| Other Alpine packages | Mostly MIT, BSD, GPL and LGPL |

This table is an overview. The license texts and license details in the image are authoritative:

| Path in the image | Content |
|---|---|
| `/opt/spx/LICENSE.txt`, `/usr/share/doc/spx-gc/licenses/SPX-GC.txt` | License of SPX-GC |
| `/usr/share/doc/spx-gc/licenses/Node.js.txt` | License of Node.js, including the licenses of its bundled libraries |
| `/opt/spx/node_modules/<package>/` | License files of the npm packages of SPX-GC |
| `/usr/local/lib/node_modules/<package>/` | License files of npm and its bundled packages |
| `/lib/apk/db/installed` | License of every Alpine package (lines starting with `L:`). Alpine packages usually contain no license texts |
| `/usr/share/doc/spx-gc/LICENSE`, `/usr/share/doc/spx-gc/NOTICE` | License and notice of this repository |

Show the licenses of all Alpine packages in the image:

```bash
docker run --rm --entrypoint apk ghcr.io/open-streamserver/spx-gc:latest info -a 2>/dev/null | grep -A1 'license:'
```

## Source code

Every image contains a list of all components with their exact version and the address of the corresponding source code:

```bash
docker run --rm --entrypoint cat ghcr.io/open-streamserver/spx-gc:latest /usr/share/doc/spx-gc/sources.tsv
```

| Component | Source |
|---|---|
| SPX-GC | The exact commit on GitHub. This repository also keeps a copy of every version it builds from, as tags `upstream/<tag>` and branch `upstream/<branch>` |
| Node.js | The release tag on GitHub |
| npm packages | The package archives in the npm registry, as recorded in `package-lock.json` of SPX-GC |
| Alpine packages | The package pages of Alpine Linux, which link to the build recipes and source archives |

The commands that assemble the image are in the [Dockerfile](../../Dockerfile) and the scripts of this repository. If a source is
not available at the given address, please open an [issue](https://github.com/open-streamserver/spx-gc/issues).

## Changes to third-party programs

Node.js, the npm packages and the Alpine packages are installed unmodified. The optional npm package `serialport` is not
installed.

SPX-GC is changed: API endpoints restored from v.1.3.0, telemetry, promotion and registration removed, settings kept when
saving, API overview page prepared and operation below a subpath added. Every change is a patch in [patches](../../patches) or a
file in [overlay](../../overlay); both are also included in the image in `/usr/share/doc/spx-gc/changes/`. Details:
[Developer: Changes to SPX-GC](developer.md#changes-to-spx-gc).

## Redistribution

Anyone who redistributes the image or an image based on it must comply with the licenses of the included programs. For programs
under the GPL (for example BusyBox and Bash) this includes providing the corresponding source code.

## Trademarks

SPX and SPX Graphics are names of their respective owner. Node.js is a trademark of the OpenJS Foundation. Alpine Linux is a name
of the Alpine Linux Development Team. All other trademarks belong to their respective owners.

The names are used only to describe the content of the image. This is an independent community project. It is not affiliated
with, endorsed by or sponsored by SPX Graphics, the OpenJS Foundation or the Alpine Linux project. The commercial SPX editions and
their features are not part of this image.

## Disclaimer

The image is provided without warranty of any kind, as described in the [MIT License](../../LICENSE) and the licenses of the
included programs.
