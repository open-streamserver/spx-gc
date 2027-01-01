# Operator

**English** | [Deutsch](../de/operator.md)

[Home](../../README.md) | [Overview](README.md) | **Operator** | [Administrator](administrator.md) | [Developer](developer.md) | [Licenses](licenses.md)

This page is for everyone who prepares and plays out graphics with SPX. Installation and server settings are described on the
[Administrator](administrator.md) page.

The user interface is in German by default. This page uses the English names. To switch the language for everyone, the
administrator sets `SPX_LANGUAGE`; without it, the language can be changed in SPX under **Einstellungen** (settings).

- [Opening SPX](#opening-spx)
- [Projects, rundowns and templates](#projects-rundowns-and-templates)
- [Renderer in OBS](#renderer-in-obs)
- [Working together](#working-together)
- [Remote control](#remote-control)
- [Differences from the original](#differences-from-the-original)
- [Common questions](#common-questions)

## Opening SPX

1. Open the address given by the administrator, for example `https://server.example.org/spx/`.
2. Log in if the browser or a login page asks for it.

The home page lists the projects. A current desktop browser is recommended. SPX is operated with the mouse and the keyboard, a
phone screen is too small for it.

## Projects, rundowns and templates

| Term | Meaning |
|---|---|
| Project | Collection of rundowns and the list of templates that may be used in them |
| Rundown | Ordered list of graphics for a show. Every entry is a template with its texts, images or data |
| Template | HTML graphic, for example a lower third. Templates are files on the server, the administrator adds new ones |
| Layer | Level on which a graphic is played. Graphics on higher layers cover lower ones |

On the first start, the sample project `MyFirstProject` with the included templates is created. It shows how rundowns are
structured and can be deleted later.

Playing out in a rundown:

- Select an entry and press **Play** to show it, **Stop** to hide it.
- **Continue** advances graphics with several steps, for example the next line of a ticker.
- Changes to the texts of an entry apply the next time it is played.

## Renderer in OBS

The renderer is the page on which the graphics appear. It has a transparent background.

1. In OBS: **Sources** → **+** → **Browser**.
2. URL: the renderer address from the administrator, usually `http://127.0.0.1:5656/renderer` on the server itself.
3. Width and height: `1920` × `1080` (or `3840` × `2160` if SPX is set to 4K).
4. Enable **Control audio via OBS** if templates play sounds.

The renderer needs no login. If it is loaded through the public address with a login, OBS must be able to log in there as
well. The direct address on the server avoids this.

Several renderers can be open at the same time, for example in OBS and in a browser window for checking. All of them show
the same graphics.

The **Preview** in the SPX user interface shows the graphic of the selected entry before it goes on air.

## Working together

Everyone who has SPX open sees the same projects and rundowns. Playing out affects every renderer. Before changing a rundown
during a live broadcast, agree on who is operating, and avoid editing the same rundown in two browsers at the same time.

## Remote control

SPX can be controlled through its HTTP API, for example with a Stream Deck and Bitfocus Companion or with scripts. The page
`/api/v1/` of the SPX address (for example `https://server.example.org/spx/api/v1/`) lists all commands with examples.

If the administrator has set an API key, every call needs it:

- `GET`: as parameter, for example `/api/v1/rundown/focusNext?apikey=<key>`
- `POST`: as field `apikey` in the JSON body

A call without a valid key is answered with a JSON object that contains `error`.

Commonly used commands:

| Command | Effect |
|---|---|
| `GET /api/v1/rundown/load?file=<project>/<rundown>` | Open a rundown in the user interface |
| `GET /api/v1/rundown/focusNext`, `/focusPrevious`, `/focusFirst`, `/focusLast` | Select another entry |
| `GET /api/v1/item/play`, `/item/continue`, `/item/stop` | Play, continue or stop the selected entry |
| `GET /api/v1/item/play/<id>` | Play an entry of the open rundown by its ID |
| `GET /api/v1/controlRundownItemByID?file=<project>/<rundown>&item=<id>&command=play` | Control an entry of any rundown |
| `POST /api/v1/directplayout` | Play a template directly, without a rundown |
| `GET /api/v1/rundown/stopAllLayers` | Hide everything |

Companion has a module for SPX. Enter the address of the SPX server there, on the server itself `127.0.0.1` with port `5656`.

## Differences from the original

- All commands of the control API are available, except `executeScript`. It is marked with a lock on the page `/api/v1/` and
  answers with HTTP 403, because it would start programs on the server.
- SPX does not show notes on new versions. Updates come with the image, see
  [Administrator: Updates](administrator.md#updates).
- There is no registration, no promotion and no links to the commercial SPX editions.
- The button that opens a folder on the server is disabled. Files are exchanged by the administrator.

## Common questions

**The renderer in OBS stays empty.** Check the URL of the browser source and play an entry in SPX. After a restart of SPX, the
renderer reconnects by itself. If not: right-click the source in OBS → **Properties** → **Refresh cache of current page**.

**A graphic does not look like in the preview.** Check the size of the browser source in OBS. It must match the resolution of
SPX (1920 × 1080 for HD).

**Where do new templates come from?** The administrator copies them to the server, see
[Administrator: Data](administrator.md#data).

**Changes in the settings are gone after a restart.** Values that the administrator sets through the server configuration win
at every start. Ask the administrator to change them there.
