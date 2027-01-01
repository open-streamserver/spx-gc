# Dokumentation

[English](../en/README.md) | **Deutsch**

[Startseite](../../README.md) | **Übersicht** | [Bediener](operator.md) | [Administrator](administrator.md) | [Entwickler](developer.md) | [Lizenzen](licenses.md)

Die Dokumentation ist nach Aufgaben getrennt:

| Seite | Für wen | Inhalt |
|---|---|---|
| [Bediener](operator.md) | Personen, die im Browser mit SPX arbeiten | Oberfläche, Renderer in OBS, Fernsteuerung, Unterschiede zum Original |
| [Administrator](administrator.md) | Personen, die den Container auf einem Server betreiben | Installation, Reverse Proxy, Unterpfad, Einstellungen, Daten, Updates, Fehlersuche |
| [Entwickler](developer.md) | Personen, die das Repository pflegen und das Image bauen | Aufbau, Workflow, Patches, Tests, lokaler Build |
| [Lizenzen](licenses.md) | Personen, die das Image nutzen oder weitergeben | Lizenzen, Quellcode, Änderungen, Marken |

## Inhalt des Images

Der SPX Graphics Controller ([TuomoKu/SPX-GC](https://github.com/TuomoKu/SPX-GC)) steuert HTML-Grafiken wie Bauchbinden,
Ticker und Logos. Er spielt sie auf einer Renderer-Seite aus, die OBS, vMix, CasparCG oder ein Browser lädt.

Das Image wird unter `ghcr.io/open-streamserver/spx-gc` veröffentlicht und lässt sich ohne Anmeldung laden. Es wird für
`linux/amd64` gebaut.

| Bestandteil | Details |
|---|---|
| SPX-GC | Open-Source-Ausgabe (MIT-Lizenz), neuester Versions-Tag oder aktueller Entwicklungsstand, siehe [Tags](administrator.md#tags) |
| Basis | `node:lts-alpine`, immer die aktuelle Node.js-LTS-Version |
| Benutzer | UID 1000, Gruppe 0. Läuft auch mit jeder anderen UID |
| Port | `5656/tcp` (HTTP und WebSocket) |
| Daten | `/data`, ein Volume für Konfiguration, Vorlagen, Projekte und Logs |
| Oberfläche | Standardmäßig Deutsch, mit `SPX_LANGUAGE` änderbar |

Änderungen gegenüber dem Original-SPX-GC:

- **Vollständige Control-API:** Die Endpunkte, die ab v.1.4.1 nur noch mit „not available in SPX Solo“ antworten, sind aus
  v.1.3.0 wiederhergestellt. Nur `executeScript` bleibt abgeschaltet, weil es Programme auf dem Server starten würde.
- **Keine Datenübertragung an den Hersteller:** Der Code für Update- und Werbeabfragen, Nutzungsstatistik und Registrierung
  ist aus dem Image entfernt, nicht nur abgeschaltet.
- **Keine Werbung und keine Registrierung** in der Oberfläche.
- **Betrieb unter einem Unterpfad** wie `https://example.org/spx/` mit `SPX_BASE_PATH`.
- **Konfiguration über Umgebungsvariablen** und Secrets, siehe [Administrator: Einstellungen](administrator.md#einstellungen).

Alle Änderungen stehen unter [Entwickler: Änderungen an SPX-GC](developer.md#änderungen-an-spx-gc).
