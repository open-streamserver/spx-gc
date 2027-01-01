# spx-gc
[![Build images](https://github.com/open-streamserver/spx-gc/actions/workflows/build.yml/badge.svg)](https://github.com/open-streamserver/spx-gc/actions/workflows/build.yml)

**English** – Container image of the SPX Graphics Controller (open source edition of [SPX-GC](https://github.com/TuomoKu/SPX-GC)), which controls HTML graphics such as lower thirds, tickers and logos and plays them out on a renderer page for OBS and other programs. The image contains the complete control API, runs below a subpath if required and contains no code that sends data to the manufacturer. It is rebuilt automatically for every new SPX-GC version and every new development state.
→ [Documentation in English](docs/en/README.md)

**Deutsch** – Container-Image des SPX Graphics Controller (Open-Source-Ausgabe von [SPX-GC](https://github.com/TuomoKu/SPX-GC)), der HTML-Grafiken wie Bauchbinden, Ticker und Logos steuert und sie auf einer Renderer-Seite für OBS und andere Programme ausspielt. Das Image enthält die vollständige Control-API, läuft bei Bedarf unter einem Unterpfad und enthält keinen Code, der Daten an den Hersteller schickt. Es wird für jede neue SPX-GC-Version und jeden neuen Entwicklungsstand automatisch neu gebaut.
→ [Dokumentation auf Deutsch](docs/de/README.md)

| Image | SPX-GC |
|---|---|
| `ghcr.io/open-streamserver/spx-gc:latest` | Newest version / neueste Version |
| `ghcr.io/open-streamserver/spx-gc:dev` | Current development state / aktueller Entwicklungsstand |

All tags: [Tags](docs/en/administrator.md#tags)

Alle Tags: [Tags](docs/de/administrator.md#tags)

## License / Lizenz

The files of this repository are licensed under the [MIT License](LICENSE). The programs in the image keep their own licenses, see [Licenses](docs/en/licenses.md).

Die Dateien dieses Repositorys stehen unter der [MIT-Lizenz](LICENSE). Die Programme im Image behalten ihre eigenen Lizenzen, siehe [Lizenzen](docs/de/licenses.md).

This is an independent community project, not affiliated with, endorsed by or sponsored by SPX Graphics, the OpenJS Foundation or the Alpine Linux project.
