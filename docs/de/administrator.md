# Administrator

[English](../en/administrator.md) | **Deutsch**

[Startseite](../../README.md) | [Übersicht](README.md) | [Bediener](operator.md) | **Administrator** | [Entwickler](developer.md) | [Lizenzen](licenses.md)

Diese Seite beschreibt den Betrieb des Images auf einem Linux-Server mit Podman und systemd (Quadlet). Die Vorlagen liegen im
Ordner [deploy](../../deploy).

- [Voraussetzungen](#voraussetzungen)
- [Installation](#installation)
- [API-Schlüssel](#api-schlüssel)
- [Zugriff und Reverse Proxy](#zugriff-und-reverse-proxy)
- [Einstellungen](#einstellungen)
- [Daten](#daten)
- [Tags](#tags)
- [Updates](#updates)
- [Ausprobieren](#ausprobieren)
- [Fehlersuche](#fehlersuche)
- [Bekannte Einschränkungen](#bekannte-einschränkungen)

## Voraussetzungen

- Linux auf x86_64 mit Podman (Quadlet) und systemd
- Reverse Proxy mit TLS und WebSocket-Unterstützung, zum Beispiel Caddy

Die Beispiele verwenden `server.example.org` für den Server, den Unterpfad `/spx` und das Image
`ghcr.io/open-streamserver/spx-gc:latest`.

## Installation

1. Verzeichnisse anlegen. Der Datenordner muss UID 1000 gehören, dem Benutzer des Containers:

   ```bash
   sudo install -d -m 0700 /srv/spx-gc /srv/spx-gc/secrets
   sudo install -d -m 0775 -o 1000 -g 0 /srv/spx-gc/data
   ```

2. `deploy/spx-gc.env` nach `/srv/spx-gc/spx-gc.env` kopieren und anpassen.
3. `deploy/spx-gc.container` nach `/etc/containers/systemd/spx-gc.container` kopieren.
4. Starten: `sudo systemctl daemon-reload && sudo systemctl start spx-gc.service`
5. Reverse Proxy einrichten, siehe [Zugriff und Reverse Proxy](#zugriff-und-reverse-proxy).

Beim ersten Start füllt der Container `/srv/spx-gc/data` mit den mitgelieferten Vorlagen, dem Beispielprojekt und einer
`config.json`.

## API-Schlüssel

Beim ersten Start legt die Quadlet-Vorlage einen Schlüssel für die Control-API in `/srv/spx-gc/secrets/apikey` an. Die Datei
bleibt erhalten. Bei jedem Start wird daraus ein Podman-Secret erzeugt und beim Stoppen wieder entfernt. Der Container liest es
unter `/run/secrets/spx-apikey` (`SPX_APIKEY_FILE`).

Programme, die die API nutzen (Companion, Skripte), brauchen diesen Schlüssel, siehe
[Bediener: Fernsteuerung](operator.md#fernsteuerung). Anzeigen mit `sudo cat /srv/spx-gc/secrets/apikey`. Zum Ändern die Datei
ersetzen und den Dienst neu starten.

**Ohne Schlüssel:** in `[Container]` die Zeilen `Secret=` und `Environment=SPX_APIKEY_FILE=…` sowie in `[Service]`
`ExecStartPre=` und `ExecStopPost=` entfernen. Dann kann jeder, der Port 5656 erreicht, SPX steuern und über die API Dateien
schreiben.

Der Schlüssel gehört nicht in die env-Datei. `SPX_APIKEY` und `SPX_APIKEY_FILE` dürfen nicht gleichzeitig gesetzt sein.

## Zugriff und Reverse Proxy

Der Container veröffentlicht Port 5656 nur auf `127.0.0.1`. Der Reverse Proxy macht SPX von außen erreichbar, mit TLS und
Anmeldung.

In diesem Aufbau hat SPX keine eigene Anmeldung. **Der Reverse Proxy muss eine verlangen**, zum Beispiel mit `basic_auth` in
Caddy oder über das Single Sign-on des Servers. Ohne Anmeldung kann jeder, der die Adresse kennt, die Grafiken steuern.

### Unter einem Unterpfad

Mit `SPX_BASE_PATH=/spx` nimmt SPX Anfragen unter `/spx/…` an und entfernt das Präfix selbst. Der Reverse Proxy reicht `/spx/*`
also **unverändert** weiter und darf das Präfix nicht abschneiden. Die Vorlage ist `deploy/spx-gc.caddyfile`; sie wird im
Site-Block der Server-Domain importiert:

```caddyfile
server.example.org {
	import /etc/caddy/spx-gc.caddyfile
}
```

Was der Container für Anfragen tut, die mit Präfix ankommen:

- Absolute Pfade auf SPX-Routen und -Ordner in ausgelieferten HTML-, CSS- und JavaScript-Dateien bekommen das Präfix
  (`"/css/…"` wird zu `"/spx/css/…"`). Das gilt auch für Vorlagen in `ASSETS`.
- socket.io (Oberfläche und Renderer) verbindet sich über `/spx/socket.io/`.
- Weiterleitungen und der Pfad des Sitzungs-Cookies bekommen das Präfix, so kommt sich das Cookie nicht mit anderen
  Anwendungen unter derselben Domain in die Quere.

Ohne Präfix bleibt SPX unter `/` erreichbar, zum Beispiel unter `http://127.0.0.1:5656/renderer` auf dem Server.

Pfade, die erst im Browser aus Daten zusammengesetzt werden (zum Beispiel ein in einem Rundown gespeicherter absoluter
Bildpfad wie `/media/bild.png`), kommen ohne Präfix beim Reverse Proxy an. Die mitgelieferten Vorlagen verwenden relative Pfade
und sind nicht betroffen. Als Absicherung kann der Reverse Proxy solche Anfragen an der Seite erkennen, von der sie kommen
(Referer-Header):

```caddyfile
	@spx_without_prefix header_regexp Referer ^https?://[^/]+/spx/
	handle @spx_without_prefix {
		reverse_proxy 127.0.0.1:5656
	}
```

### Mit eigenem Hostnamen

Für `https://spx.example.org/` bleibt `SPX_BASE_PATH` leer, und alles wird weitergeleitet:

```caddyfile
spx.example.org {
	reverse_proxy 127.0.0.1:5656
}
```

### Renderer und API auf dem Server

Die Renderer-Seite `/renderer` braucht in SPX keine Anmeldung. OBS und andere Programme auf demselben Server laden sie am besten
direkt unter `http://127.0.0.1:5656/renderer`, dann hängen sie nicht an der Anmeldung des Reverse Proxys. Dasselbe gilt für
Companion und die API. Laufen diese Programme auf einem anderen Rechner, im Quadlet bei `PublishPort=` statt `127.0.0.1` eine
passende Adresse eintragen und den API-Schlüssel beibehalten.

Die Beispiel-Links auf der API-Übersichtsseite `/api/v1/` zeigen die interne Adresse des Containers (Hostname und Port), wie im
Original.

## Einstellungen

Alles, was **nicht** gesetzt ist, bleibt so, wie es in der `config.json` steht, und lässt sich in der SPX-Oberfläche
(**Einstellungen**) ändern. Eine gesetzte Variable gewinnt **bei jedem Start**: Änderungen an diesem Wert in der Oberfläche
sind nach einem Neustart weg.

### Betrieb

| Variable | Standard | Beschreibung |
|---|---|---|
| `SPX_PORT` | `5656` | Port, auf dem SPX im Container lauscht (IPv4 und IPv6). Wird immer in die `config.json` geschrieben. |
| `SPX_BASE_PATH` | – | Unterpfad, unter dem SPX zusätzlich zu `/` erreichbar ist, zum Beispiel `/spx`. Erlaubt sind Buchstaben, Ziffern und `. _ ~ -`, auch mehrstufig (`/grafik/spx`). Siehe [Unter einem Unterpfad](#unter-einem-unterpfad). |
| `TZ` | `UTC` | Zeitzone der Zeitstempel in den Logs, zum Beispiel `Europe/Berlin`. |
| `SPX_SEED` | `initial` | Befüllen von `/data/ASSETS` mit den mitgelieferten Vorlagen, Plugins und Beispielgrafiken: `initial` = nur wenn `ASSETS` leer ist, `always` = bei jedem Start fehlende Dateien ergänzen (vorhandene bleiben unverändert, so kommen neue Vorlagen nach einem Update dazu), `never` = nie. Bei `initial` und `always` wird das Beispielprojekt nur angelegt, wenn `DATAROOT` leer ist. |
| `SPX_LOG_RETENTION_DAYS` | `14` | Beim Start werden Dateien in `/data/LOG` gelöscht, die älter als so viele Tage sind. `0` = nie löschen. Alle Meldungen gehen zusätzlich auf stdout und damit ins Journal. |

### SPX-Einstellungen

| Variable | Standard bei neuer `config.json` | Beschreibung |
|---|---|---|
| `SPX_LANGUAGE` | `german` | Sprache der Oberfläche: `german`, `english`, `dutch`, `finnish`, `japanese`, `portuguese`, `simplifiedChinese`, `swedish` (auch mit `.json`). Ein unbekannter Wert bricht den Start mit einer Liste der verfügbaren Sprachen ab. |
| `SPX_HOSTNAME` | `SPX-<Hostname des Containers>` | Anzeigename der SPX-Instanz. |
| `SPX_LOGLEVEL` | `info` | `error`, `warn`, `info`, `verbose` oder `debug`. |
| `SPX_RESOLUTION` | `HD` | Auflösung des Renderers: `HD` (1920×1080), `4K` (3840×2160) oder `AUTO` (passt sich dem Fenster an). |
| `SPX_TEMPLATE_SOURCE` | `spx-ip-address` | Woher CasparCG die Vorlagen lädt. Nur für die Ausspielung mit CasparCG nötig. Eine URL wie `http://spx-gc:5656` oder `casparcg-template-path`. |
| `SPX_DISABLE_CONFIG_UI` | `false` | `true` sperrt die Einstellungsseite von SPX (sinnvoll, wenn alles über Variablen kommt). |
| `SPX_CONFIG_JSON` | – | Beliebiges JSON-Objekt, das in die `config.json` gemischt wird (Deep-Merge, Listen werden ersetzt), für alles ohne eigene Variable, zum Beispiel `{"osc":{"enable":true,"port":57121}}` oder CasparCG-Server unter `casparcg.servers`. Die Variablen oben haben Vorrang. |

### Anmeldung und API

SPX hat eine eigene, einfache Anmeldung mit einem Benutzer. In einer **neuen** `config.json` ist sie **aus**, weil der
Zugriffsschutz vor dem Container passiert. Der Container meldet das bei jedem Start im Log.

| Variable | Beschreibung |
|---|---|
| `SPX_USERNAME` | Benutzername der SPX-Anmeldung. Leer gesetzt (`SPX_USERNAME=`) schaltet die Anmeldung ausdrücklich ab. Gesetzt und nicht leer, ist `SPX_PASSWORD` Pflicht. |
| `SPX_PASSWORD` / `SPX_PASSWORD_FILE` | Passwort oder Pfad zu einer Datei, die es enthält (zum Beispiel ein Podman-Secret unter `/run/secrets/`). Wird so in der `config.json` abgelegt, wie SPX es selbst tut. |
| `SPX_APIKEY` / `SPX_APIKEY_FILE` | Schlüssel für die Control-API (`/api/v1/…`), siehe [API-Schlüssel](#api-schlüssel). Leer = API ohne Schlüssel. **Achtung:** Ist die SPX-Anmeldung an, lehnt SPX ohne Schlüssel alle API-Aufrufe ab. |

Eine Variable und ihre `…_FILE`-Variante dürfen nicht gleichzeitig gesetzt sein.

### Vom Container fest vorgegeben

Diese Werte werden bei jedem Start erzwungen, auch wenn sie in der Oberfläche geändert wurden: `port` (aus `SPX_PORT`),
`dataroot` = `/data/DATAROOT/`, `logfolder` = `/data/LOG/`, `launchBrowser` = aus, `disableOpenFolderCommand` = an.

Speichern auf der Einstellungsseite von SPX schreibt nur die Werte, die dort ein Feld haben. API-Schlüssel und Vorlagenquelle
bleiben durch eine Änderung im Image erhalten. Andere Werte ohne Feld (zum Beispiel OSC, `disableConfigUI`) fehlen danach bis
zum nächsten Neustart; per Variable gesetzte Werte stellt der Start wieder her.

## Daten

| Pfad im Container | Auf dem Server (Vorlage) | Inhalt |
|---|---|---|
| `/data/config.json` | `/srv/spx-gc/data/config.json` | SPX-Konfiguration. SPX überschreibt sie, wenn in der Oberfläche Einstellungen gespeichert werden. |
| `/data/ASSETS/` | `/srv/spx-gc/data/ASSETS/` | Vorlagen (`templates/`), Plugins, Bilder, CSV- und Excel-Daten |
| `/data/DATAROOT/` | `/srv/spx-gc/data/DATAROOT/` | Projekte mit ihren Rundowns |
| `/data/LOG/` | `/srv/spx-gc/data/LOG/` | Logdateien |

Neue Vorlagen kommen nach `ASSETS/templates/<Ordner>/`. Danach lassen sie sich in SPX einem Projekt hinzufügen. Die Dateien
müssen für UID 1000 lesbar sein, zum Beispiel: `sudo chown -R 1000:0 /srv/spx-gc/data/ASSETS/templates/<Ordner>`.

`/data` muss für den Benutzer des Containers beschreibbar sein (standardmäßig UID 1000). Das Image läuft auch mit jeder anderen
UID (Quadlet `User=`), solange `/data` für sie beschreibbar ist. `/data/ASSETS` lässt sich zusätzlich als eigenes Volume
einbinden, zum Beispiel um Vorlagen mit anderen Programmen zu teilen.

Das Image deklariert absichtlich kein `VOLUME`. Ohne eingebundenes `/data` sind die Daten beim Entfernen des Containers weg.

Für eine Sicherung genügt `/srv/spx-gc/data` (und `/srv/spx-gc/secrets` für den API-Schlüssel).

## Tags

| Tag | Bedeutung |
|---|---|
| `latest` | Neueste SPX-GC-Version |
| `1.4.1` | Genau diese SPX-GC-Version. Wird neu gebaut, wenn sich das Basis-Image oder das Rezept ändert |
| `1.4` | Neueste Version der Reihe 1.4 |
| `dev` | Aktueller Entwicklungsstand des SPX-GC-Standard-Branches. Kann unfertig sein |
| `dev-8bb7ec4` | Entwicklungsstand genau dieses SPX-GC-Commits (erste 7 Zeichen) |

Ein Image wird nur neu gebaut, wenn sich etwas geändert hat: eine neue SPX-GC-Version oder ein neuer Commit, ein neues
Node.js-Basis-Image oder eine Änderung an diesem Repository. Ohne Änderung bleibt der Digest gleich, und `podman auto-update`
startet nichts neu.

## Updates

- Mit `AutoUpdate=registry` im Quadlet holt `podman auto-update` neue Images. Der Container startet neu, und der Renderer ist
  kurz leer. Außerhalb von Sendezeiten einplanen.
- Von Hand: `sudo podman auto-update`, oder `sudo podman pull <Image>` und danach den Dienst neu starten.
- Um eine bestimmte Version festzuhalten, im Quadlet statt `latest` einen Versions-Tag wie `1.4.1` eintragen.
- Mit `SPX_SEED=always` kommen nach einem Update neue Vorlagen einer neueren SPX-Version nach `ASSETS`.
- Bestandteile eines Images mit ihren Versionen anzeigen:

  ```bash
  sudo podman run --rm --entrypoint cat ghcr.io/open-streamserver/spx-gc:latest /usr/share/doc/spx-gc/sources.tsv
  ```

- Jedes veröffentlichte Image hat eine signierte Attestierung. Sie belegt, aus welchem Workflow und welchem Commit das Image
  gebaut wurde. Prüfen lässt sie sich mit der [GitHub CLI](https://cli.github.com/):

  ```bash
  gh attestation verify oci://ghcr.io/open-streamserver/spx-gc:latest --repo open-streamserver/spx-gc
  ```

## Ausprobieren

Ohne Quadlet und Reverse Proxy, für einen ersten Blick auf einem lokalen Rechner:

```bash
podman volume create spx-gc-data
podman run --rm -p 127.0.0.1:5656:5656 -e TZ=Europe/Berlin -v spx-gc-data:/data \
  ghcr.io/open-streamserver/spx-gc:latest
```

Danach `http://localhost:5656/` (Oberfläche) und `http://localhost:5656/renderer` (Ausspielung) öffnen.

## Fehlersuche

Alle Meldungen stehen im Journal: `journalctl -u spx-gc.service`. Meldungen des Startskripts beginnen mit `[spx-entrypoint]`.

| Meldung oder Beobachtung | Bedeutung und Abhilfe |
|---|---|
| `/data is not writable for UID …` | Der Datenordner gehört einem anderen Benutzer: `sudo chown 1000:0 /srv/spx-gc/data` |
| `/data does not exist` | `Volume=` fehlt im Quadlet |
| `… and …_FILE are both set` | Ein Wert ist sowohl in der env-Datei als auch als Secret gesetzt. Einen davon entfernen |
| `SPX_LANGUAGE=… does not exist` | Unbekannte Sprache, die Meldung listet die verfügbaren |
| `SPX_BASE_PATH=… is invalid` | Erlaubt sind nur Buchstaben, Ziffern und `. _ ~ -`, zum Beispiel `/spx` |
| `… is not a valid SPX configuration` | Die `config.json` ist beschädigt. Reparieren oder löschen, beim nächsten Start wird eine neue angelegt |
| `SPX login is on, but no API key is set` | Mit `SPX_USERNAME` braucht die API auch `SPX_APIKEY` |
| Die Seite lädt ohne Gestaltung, oder Links führen an die falsche Adresse | Der Reverse Proxy schneidet das Präfix ab (`handle_path` statt `handle`), oder `SPX_BASE_PATH` passt nicht zum Pfad |
| Die Oberfläche lädt, reagiert aber nicht, oder der Renderer bleibt leer | Der Reverse Proxy reicht keine WebSockets durch |
| API-Aufrufe antworten mit `{"error": …}` | Der API-Schlüssel fehlt oder ist falsch |
| `executeScript` antwortet mit HTTP 403 | Gewollt, der Befehl ist in diesem Image abgeschaltet |

## Bekannte Einschränkungen

- Das optionale npm-Paket `serialport` ist nicht enthalten. OSC über eine serielle Schnittstelle ist deshalb nicht verfügbar;
  OSC über das Netzwerk funktioniert.
- Das Öffnen eines Ordners auf dem Server aus der Oberfläche ist abgeschaltet, es hätte in einem Container keine Wirkung.
- SPX zeigt keine Hinweise auf neue Versionen, weil dieser Code zusammen mit der Datenübertragung an den Hersteller entfernt
  wurde.
- Die Patches passen auf SPX-GC ab v.1.4.1. Ältere Versionen lassen sich nicht bauen.
