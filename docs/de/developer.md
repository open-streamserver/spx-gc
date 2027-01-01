# Entwickler

[English](../en/developer.md) | **Deutsch**

[Startseite](../../README.md) | [Übersicht](README.md) | [Bediener](operator.md) | [Administrator](administrator.md) | **Entwickler** | [Lizenzen](licenses.md)

Diese Seite richtet sich an alle, die das Repository pflegen, das Image bauen lassen oder die Änderungen an SPX-GC anpassen.
Code-Kommentare und Build-Meldungen sind auf Englisch.

- [Aufbau des Repositorys](#aufbau-des-repositorys)
- [Einrichtung auf GitHub](#einrichtung-auf-github)
- [Ablauf eines Builds](#ablauf-eines-builds)
- [Änderungen an SPX-GC](#änderungen-an-spx-gc)
- [Patch anpassen](#patch-anpassen)
- [Tests beim Build](#tests-beim-build)
- [Lokal bauen](#lokal-bauen)
- [Build-Fehler einordnen](#build-fehler-einordnen)
- [Dokumentation pflegen](#dokumentation-pflegen)

## Aufbau des Repositorys

Das Repository enthält keine Kopie von SPX-GC, nur das Rezept: Der Quellcode wird bei jedem Build geholt, die Änderungen werden
als Patches und zusätzliche Dateien angewendet.

| Pfad | Inhalt |
|---|---|
| `Dockerfile` | Build-Stufen auf `node:lts-alpine` |
| `.github/workflows/build.yml` | Spiegelt SPX-GC, prüft auf Updates, baut, testet, veröffentlicht |
| `.github/dependabot.yml` | Schlägt Updates für die im Workflow verwendeten Actions vor |
| `patches/*.patch` | Änderungen an Original-Dateien von SPX-GC, in Namensreihenfolge angewendet |
| `overlay/` | Zusätzliche Dateien, werden vor den Patches in den Quellcode kopiert |
| `overlay/routes/spx-gc-extras.js` | Wiederhergestellte API-Endpunkte, API-Übersichtsseite, Umleitung von `/register` |
| `overlay/utils/spx-base-path.js` | Betrieb unter einem Unterpfad (`SPX_BASE_PATH`) |
| `rootfs/usr/local/bin/spx-entrypoint` | Bereitet `/data` und `config.json` vor und startet dann SPX |
| `rootfs/usr/local/bin/spx-healthcheck` | Healthcheck: Prozess läuft und Port lauscht |
| `scripts/mirror-upstream.sh` | Spiegelt die Versions-Tags und den Standard-Branch von SPX-GC in dieses Repository |
| `scripts/resolve-source.sh` | Ermittelt den SPX-GC-Stand und die Tags eines Kanals |
| `scripts/fetch-source.sh` | Entpackt einen SPX-GC-Stand nach `src/`, kopiert `overlay/` und wendet `patches/` an |
| `scripts/write-sources.sh` | Schreibt `sources.tsv` im Image |
| `scripts/test-image.sh` | Testet das fertige Image |
| `deploy/` | Vorlagen für Quadlet, env-Datei und Caddy |
| `licenses/SPX-GC.txt` | Lizenz von SPX-GC |

`src/` und `source.env` legt `fetch-source.sh` an, sie gehören nicht ins Repository.

## Einrichtung auf GitHub

Secrets sind nicht nötig: Der Workflow meldet sich mit dem automatisch bereitgestellten `GITHUB_TOKEN` an.

1. Das Repository nach GitHub pushen. Der erste Push auf `main` startet den Workflow **Build images**.
2. Nach dem ersten erfolgreichen Lauf das Paket öffentlich schalten: Startseite der Organisation → **Packages** → `spx-gc` →
   **Package settings** → **Change visibility** → **Public**.

Der Image-Name richtet sich nach dem Repository: `ghcr.io/<Besitzer>/<Repository>`.

GitHub deaktiviert zeitgesteuerte Workflows in öffentlichen Repositorys nach 60 Tagen ohne Aktivität im Repository. Im Reiter
**Actions** lassen sie sich wieder aktivieren.

## Ablauf eines Builds

Der Workflow **Build images** läuft

- bei Änderungen an den Build-Dateien im Branch `main`,
- bei Pull Requests, die diese Dateien ändern (gebaut und getestet, aber nie veröffentlicht),
- täglich um 04:41 UTC,
- bei manuellem Start.

**Job „Mirror SPX-GC“** (nicht bei Pull Requests) kopiert jeden Versions-Tag von SPX-GC als Tag `upstream/<Tag>` (zum Beispiel
`upstream/v.1.4.1`) und den Standard-Branch als Branch `upstream/<Branch>` in dieses Repository. Gespiegelte Tags werden nie
überschrieben. Verschiebt der Autor einen Tag nachträglich, gibt es nur eine Warnung. Der Branch folgt dem Upstream-Stand. Die
Builds nehmen den Quellcode aus diesen gespiegelten Ständen. So lässt sich jedes veröffentlichte Image nachvollziehen, auch
wenn sich SPX-GC ändert oder verschwindet.

**Jobs „release“ und „dev“** sind voneinander unabhängig. Schlägt einer fehl, wird der andere trotzdem veröffentlicht. Jeder tut
Folgendes:

1. SPX-GC-Stand (`scripts/resolve-source.sh`) und Digest von `node:lts-alpine` ermitteln.

   | Kanal | SPX-GC-Stand | Tags |
   |---|---|---|
   | `release` | Neuester Versions-Tag | `<Version>`, `<Minor>`, wenn es die neueste ihrer Reihe ist, `latest`, wenn es der neueste Tag ist |
   | `dev` | Aktueller Commit des Standard-Branches | `dev`, `dev-<Commit>` |

2. Diese Werte und eine Prüfsumme des Rezepts mit den Labels des veröffentlichten Images vergleichen (bei `release` `latest`
   bzw. der Versions-Tag, bei `dev` `dev`). Hat sich nichts geändert, endet der Job hier, und der Digest bleibt gleich.
3. Quellcode holen und patchen (`scripts/fetch-source.sh`). Pull Requests holen ihn direkt von SPX-GC.
4. Das Image mit genau dem geprüften Basis-Image bauen und die [Tests](#tests-beim-build) ausführen.
5. Das Image mit seinen Tags veröffentlichen und eine signierte Attestierung erzeugen.

Eingaben bei manuellem Start:

| Eingabe | Bedeutung |
|---|---|
| `rebuild` | `release`, `dev` oder `both`: bauen, auch wenn sich nichts geändert hat |
| `upstream_tag` | Nur `release`: diesen SPX-GC-Tag statt des neuesten bauen, zum Beispiel `v.1.4.1`. Ein älterer Tag bekommt nur seine Versions-Tags, `latest` bleibt unverändert |

Passt ein Patch nach einem SPX-GC-Update nicht mehr, bricht der betroffene Kanal mit Hinweis auf die Patch-Datei ab. Es wird nie
ein ungepatchtes Image veröffentlicht, und der andere Kanal ist nicht betroffen.

### Labels

| Label | Inhalt |
|---|---|
| `org.opencontainers.image.base.name` | Basis-Image (`docker.io/library/node:lts-alpine`) |
| `org.opencontainers.image.base.digest` | Digest des Basis-Images |
| `org.opencontainers.image.revision` | Commit dieses Repositorys, aus dem das Image gebaut wurde |
| `org.opencontainers.image.created` | Zeitpunkt des Builds |
| `org.opencontainers.image.version` | SPX-GC-Version (`1.4.1`) oder `dev-<Commit>` |
| `io.github.open-streamserver.channel` | `release` oder `dev` |
| `io.github.open-streamserver.spx-gc.ref` | SPX-GC-Tag oder -Branch |
| `io.github.open-streamserver.spx-gc.commit` | SPX-GC-Commit |
| `io.github.open-streamserver.recipe.sha256` | Prüfsumme der Dateien, aus denen das Image gebaut wird |

```bash
skopeo inspect --config docker://ghcr.io/open-streamserver/spx-gc:latest | jq .config.Labels
```

## Änderungen an SPX-GC

Jede Änderung ist ein Patch in `patches/` oder eine Datei in `overlay/`. Beides liegt auch im Image unter
`/usr/share/doc/spx-gc/changes/`. Der Text vor `diff --git` in jedem Patch erklärt, was er tut.

| Patch | Änderung |
|---|---|
| `0001-include-extra-routes.patch` | Bindet `overlay/routes/spx-gc-extras.js` in `server.js` vor den Original-Routen ein, sodass seine Routen Vorrang haben |
| `0002-home-page-without-promotion.patch` | Startseite ohne die Werbegrafik `welcome-splash-tiers.png`, ihren Link und den Hinweis „Questions or comments?“ |
| `0003-no-registration-links.patch` | Kopf- und Fußzeile ohne „Register for free…“ und „Register“ |
| `0004-keep-settings-on-save.patch` | Speichern der Einstellungen behält API-Schlüssel und Vorlagenquelle |
| `0005-remove-telemetry.patch` | Entfernt allen Code, der Daten an den Hersteller schickt |
| `0006-api-docs-without-license-notes.patch` | Bereitet die API-Übersichtsseite mit `fixApiDocs()` auf |
| `0007-base-path.patch` | Bindet `overlay/utils/spx-base-path.js` als erste Middleware und vor socket.io ein |

### Vollständige Control-API

Ab SPX-GC v.1.4.1 antworten mehrere Endpunkte der Control-API nur noch mit HTTP 501 („not available in SPX Solo“), ihr Code ist
im Original entfernt. In v.1.3.0 waren sie unter derselben MIT-Lizenz vollständig enthalten. `overlay/routes/spx-gc-extras.js`
enthält diese Implementierungen wieder:

| Endpunkt | Zweck |
|---|---|
| `GET /api/v1/item/play/:id`, `/item/continue/:id`, `/item/stop/:id` | Eintrag im geöffneten Rundown über die ID abspielen, weiterschalten, stoppen |
| `GET /api/v1/controlRundownItemByID` | Eintrag eines beliebigen Rundowns über Datei und ID steuern |
| `POST /api/v1/directplayout` | Vorlage direkt ausspielen, ohne Rundown |
| `GET /api/v1/invokeTemplateFunction` | Funktion in einer laufenden Vorlage aufrufen |
| `GET /api/v1/invokeExtensionFunction` | Funktion einer Erweiterung im Controller aufrufen |
| `GET /api/v1/getprojects`, `/allrundowns`, `/getrundowns`, `/gettemplates` | Projekte, Rundowns und Vorlagen abfragen |
| `GET /api/v1/getlayerstate` | Belegte Ebenen im Controller abfragen |
| `GET /api/v1/rundown/get` | Den geöffneten Rundown als JSON |
| `GET`, `POST /api/v1/rundown/json` | Rundown als JSON lesen bzw. anlegen oder überschreiben |
| `GET /api/v1/getFileList` | Dateien eines Ordners in `ASSETS` auflisten |
| `POST /api/v1/saveCustomJSON` | JSON-Datei in `ASSETS/json` anlegen oder überschreiben |

Abweichungen von v.1.3.0:

- Pfadangaben aus Anfragen sind auf ihren Basisordner (`ASSETS` bzw. `DATAROOT`) beschränkt, `../` führt zu HTTP 400.
- `POST /rundown/json` schreibt in das konfigurierte `DATAROOT` (`/data/DATAROOT`).
- `GET /api/v1/executeScript` bleibt abgeschaltet (HTTP 403), weil es Programme auf dem Server starten würde.

Die API-Übersichtsseite `/api/v1/` enthält keine Hinweise auf kommerzielle SPX-Versionen und keine Schlösser bei den
wiederhergestellten Endpunkten. Nur `executeScript` behält das Schloss und bekommt einen Hinweis, dass es aus Sicherheitsgründen
abgeschaltet ist. Die Option `updateRundownItem` von `directplayout` gehört nicht zur Implementierung aus v.1.3.0 und ist aus der
Beschreibung entfernt.

### Keine Datenübertragung an den Hersteller

Das Original schickt von sich aus Daten an `smartpx.fi`:

- Beim Öffnen der Startseite fragt der Browser nach Update- und Werbehinweisen und übermittelt dabei SPX-Version,
  Betriebssystem, Anzahl der Projekte und Rundowns und den SPX-Hostnamen.
- Die Oberfläche zählt Seitenaufrufe und Befehle und schickt sie einmal am Tag an den SPX-Server, der sie per HTTP an
  `smartpx.fi` weiterleitet (zusätzlich mit einer Kennung aus der MAC-Adresse).
- Die Registrierung schickt die Formularangaben an einen externen Formulardienst.

Dieser Code ist aus dem Image entfernt: die Abfrage der Startseite, die Zählung im Browser, der Server-Endpunkt
`/api/heartbeat`, die Sammelfunktionen im Server sowie Registrierungsseite und -formular.

Nach dem Patchen durchsucht `scripts/fetch-source.sh` den gesamten Quellcode nach den bekannten Zielen (`smartpx.fi`,
`messageservice`, `spx-formbot`, `/api/heartbeat`). Findet sich nach einem SPX-GC-Update noch eine Stelle, bricht der Build ab,
statt ein Image mit Telemetrie zu veröffentlichen.

### Betrieb unter einem Unterpfad

`overlay/utils/spx-base-path.js` entfernt das Präfix aus eingehenden Anfragen (auch bei WebSocket-Upgrades), bevor Express und
socket.io sie sehen. Bei Anfragen, die mit Präfix kamen, ergänzt es das Präfix in absoluten Pfaden von HTML-, CSS- und
JavaScript-Antworten, in Weiterleitungen und im Cookie-Pfad, und es lässt den socket.io-Client über das Präfix verbinden. Ohne
`SPX_BASE_PATH` hat es keine Wirkung.

## Patch anpassen

Bricht ein Build mit der Meldung ab, dass ein Patch nicht auf SPX-GC passt, hat sich die gepatchte Stelle im Original geändert.
So wird der Patch neu erzeugt (Beispiel: Patch 0002, neuer Tag `v.1.5.0`):

```bash
git clone https://github.com/TuomoKu/SPX-GC.git /tmp/spx-upstream
cd /tmp/spx-upstream
git checkout v.1.5.0

# Änderung von Hand nachziehen, was sie tut, steht oben in der Patch-Datei
nano views/view-home.handlebars

# Beschreibung (alles vor "diff --git") übernehmen und den neuen Diff anhängen
P=/pfad/zu/spx-gc/patches/0002-home-page-without-promotion.patch
sed '/^diff --git/,$d' "$P" > /tmp/new.patch
git diff >> /tmp/new.patch
mv /tmp/new.patch "$P"
```

Danach mit `bash scripts/fetch-source.sh tag v.1.5.0 https://github.com/TuomoKu/SPX-GC.git` prüfen, dass alle Patches passen,
und die Patch-Datei committen. Die Patches müssen sowohl auf den neuesten Versions-Tag als auch auf den Standard-Branch
(`branch master`) passen.

## Tests beim Build

`scripts/test-image.sh` startet das fertige Image mit `SPX_BASE_PATH=/spx` und prüft über HTTP, bevor etwas veröffentlicht wird:

- der Container läuft nicht als root, der Healthcheck meldet gesund, `config.json` und Beispielprojekt sind vorhanden
- Oberfläche, Renderer und socket.io funktionieren unter `/spx/`, die Links tragen das Präfix, und `/` funktioniert weiterhin
- die wiederhergestellten API-Endpunkte antworten, Pfade außerhalb von `DATAROOT` werden abgelehnt, und `executeScript`
  antwortet mit 403
- die API-Übersichtsseite hat keine Hinweise auf kommerzielle Versionen und markiert `executeScript` als abgeschaltet
- die Startseite hat keine Werbung und keinen Registrierungslink, und die Programmdateien enthalten keine Telemetrie-Ziele
- Lizenztexte und `sources.tsv` sind vorhanden

Schlägt eine Prüfung fehl, zeigt das Skript das Ende des Container-Logs.

## Lokal bauen

Voraussetzungen: git, bash, jq, Docker oder Podman. Unter Windows WSL verwenden und das Repository dort auschecken.

```bash
# SPX-GC direkt von GitHub: eine Version ...
bash scripts/fetch-source.sh tag v.1.4.1 https://github.com/TuomoKu/SPX-GC.git
# ... oder der Entwicklungsstand
bash scripts/fetch-source.sh branch master https://github.com/TuomoKu/SPX-GC.git

docker build -t candidate:latest .
bash scripts/test-image.sh candidate:latest
```

Ohne Adresse nimmt `fetch-source.sh` den gespiegelten Stand aus diesem Repository (`origin`).

Welchen SPX-GC-Stand ein Kanal bauen würde:

```bash
CHANNEL=release UPSTREAM_REPO=https://github.com/TuomoKu/SPX-GC.git bash scripts/resolve-source.sh
```

## Build-Fehler einordnen

| Schritt oder Meldung | Bedeutung und Abhilfe |
|---|---|
| **Mirror SPX-GC**: Push abgelehnt | Der Job braucht `contents: write`. Prüfen, ob die Workflow-Datei verändert wurde |
| **Mirror SPX-GC**: `refusing to allow a GitHub App to create or update workflow` | SPX-GC enthält jetzt Dateien in `.github/workflows/`. Das `GITHUB_TOKEN` darf sie nicht pushen. Die Spiegelung der betroffenen Referenz aus dem Job nehmen oder sie einmal von Hand mit einem persönlichen Token pushen |
| **Check scripts** | shellcheck oder `node --check` hat einen Fehler in einem Skript gefunden |
| `… does not fit SPX-GC …` | Ein Patch passt nicht mehr, siehe [Patch anpassen](#patch-anpassen) |
| `telemetry code left after patching` | Eine neue SPX-GC-Version enthält neuen Code, der Daten verschickt. `0005-remove-telemetry.patch` erweitern |
| `… points to …, expected …` | Der gespiegelte Stand weicht vom geprüften ab, zum Beispiel weil sich der Branch zwischendurch bewegt hat. Workflow erneut starten |
| `no source address for the components above` | `write-sources.sh` hat einen Bestandteil ohne Quelladresse gefunden |
| Eine Prüfung von `test-image.sh` schlägt fehl | Das Image verhält sich nicht wie erwartet. Das Container-Log folgt auf die Prüfungen |
| **Push**: nach drei Versuchen fehlgeschlagen | Vorübergehendes Problem der Registry. Workflow erneut starten |

## Dokumentation pflegen

- Jede Seite gibt es in `docs/de` und `docs/en` mit demselben Dateinamen. Änderungen gehören in beide Fassungen.
- Links bleiben innerhalb einer Sprache. Nur die erste Zeile jeder Seite führt zur anderen Sprache.
- Neue Einstellungen kommen in `deploy/spx-gc.env` und in die Tabellen auf der Seite Administrator.
