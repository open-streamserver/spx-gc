# Lizenzen

[English](../en/licenses.md) | **Deutsch**

[Startseite](../../README.md) | [Übersicht](README.md) | [Bediener](operator.md) | [Administrator](administrator.md) | [Entwickler](developer.md) | **Lizenzen**

## Dateien dieses Repositorys

Dockerfile, Skripte, Patches, zusätzlicher Code in `overlay/`, Workflows und Dokumentation stehen unter der
[MIT-Lizenz](../../LICENSE).

`overlay/routes/spx-gc-extras.js` enthält Code aus SPX-GC v.1.3.0. Dieser Code behält die Lizenz von SPX-GC, siehe unten.

## Programme im Image

Das Image ist eine Sammlung unabhängiger Programme. Jedes Programm behält seine eigene Lizenz, die MIT-Lizenz dieses
Repositorys gilt nicht für sie. Die wichtigsten:

| Bestandteil | Lizenz |
|---|---|
| SPX Graphics Controller (SPX-GC) | MIT, Copyright (c) 2020- Tuomo Kulomaa, siehe [licenses/SPX-GC.txt](../../licenses/SPX-GC.txt) |
| Node.js | MIT, mitgelieferte Bibliotheken unter anderen Lizenzen wie BSD, ISC und Apache-2.0 |
| npm-Pakete von SPX-GC (Express, socket.io, Handlebars und andere) | Überwiegend MIT, einige ISC, BSD und Apache-2.0 |
| npm aus dem Basis-Image | Artistic-2.0, mitgelieferte Pakete unter anderen Lizenzen |
| musl | MIT |
| BusyBox | GPL-2.0-only |
| Bash | GPL-3.0-or-later |
| jq | MIT |
| tini | MIT |
| tzdata | Gemeinfrei (Public Domain) |
| Weitere Alpine-Pakete | Überwiegend MIT, BSD, GPL und LGPL |

Diese Tabelle ist eine Übersicht. Maßgeblich sind die Lizenztexte und -angaben im Image:

| Pfad im Image | Inhalt |
|---|---|
| `/opt/spx/LICENSE.txt`, `/usr/share/doc/spx-gc/licenses/SPX-GC.txt` | Lizenz von SPX-GC |
| `/usr/share/doc/spx-gc/licenses/Node.js.txt` | Lizenz von Node.js, einschließlich der Lizenzen seiner mitgelieferten Bibliotheken |
| `/opt/spx/node_modules/<Paket>/` | Lizenzdateien der npm-Pakete von SPX-GC |
| `/usr/local/lib/node_modules/<Paket>/` | Lizenzdateien von npm und seinen mitgelieferten Paketen |
| `/lib/apk/db/installed` | Lizenz jedes Alpine-Pakets (Zeilen, die mit `L:` beginnen). Alpine-Pakete enthalten meist keine Lizenztexte |
| `/usr/share/doc/spx-gc/LICENSE`, `/usr/share/doc/spx-gc/NOTICE` | Lizenz und Hinweise dieses Repositorys |

Lizenzen aller Alpine-Pakete im Image anzeigen:

```bash
docker run --rm --entrypoint apk ghcr.io/open-streamserver/spx-gc:latest info -a 2>/dev/null | grep -A1 'license:'
```

## Quellcode

Jedes Image enthält eine Liste aller Bestandteile mit ihrer genauen Version und der Adresse des zugehörigen Quellcodes:

```bash
docker run --rm --entrypoint cat ghcr.io/open-streamserver/spx-gc:latest /usr/share/doc/spx-gc/sources.tsv
```

| Bestandteil | Quelle |
|---|---|
| SPX-GC | Der genaue Commit auf GitHub. Dieses Repository bewahrt außerdem eine Kopie jeder Version auf, aus der es baut, als Tags `upstream/<Tag>` und Branch `upstream/<Branch>` |
| Node.js | Der Release-Tag auf GitHub |
| npm-Pakete | Die Paketarchive in der npm-Registry, wie in `package-lock.json` von SPX-GC festgehalten |
| Alpine-Pakete | Die Paketseiten von Alpine Linux, die auf die Build-Rezepte und Quellarchive verweisen |

Die Befehle, mit denen das Image zusammengestellt wird, stehen im [Dockerfile](../../Dockerfile) und in den Skripten dieses
Repositorys. Ist eine Quelle unter der angegebenen Adresse nicht verfügbar, bitte ein
[Issue](https://github.com/open-streamserver/spx-gc/issues) eröffnen.

## Änderungen an fremden Programmen

Node.js, die npm-Pakete und die Alpine-Pakete werden unverändert installiert. Das optionale npm-Paket `serialport` wird nicht
installiert.

SPX-GC wird verändert: API-Endpunkte aus v.1.3.0 wiederhergestellt, Telemetrie, Werbung und Registrierung entfernt,
Einstellungen beim Speichern erhalten, API-Übersichtsseite aufbereitet und Betrieb unter einem Unterpfad ergänzt. Jede Änderung
ist ein Patch in [patches](../../patches) oder eine Datei in [overlay](../../overlay); beides liegt auch im Image unter
`/usr/share/doc/spx-gc/changes/`. Details: [Entwickler: Änderungen an SPX-GC](developer.md#änderungen-an-spx-gc).

## Weitergabe

Wer das Image oder ein darauf aufbauendes Image weitergibt, muss die Lizenzen der enthaltenen Programme einhalten. Bei Programmen
unter der GPL (zum Beispiel BusyBox und Bash) gehört dazu, den zugehörigen Quellcode bereitzustellen.

## Marken

SPX und SPX Graphics sind Namen ihres jeweiligen Inhabers. Node.js ist eine Marke der OpenJS Foundation. Alpine Linux ist ein
Name des Alpine Linux Development Team. Alle anderen Marken gehören ihren jeweiligen Inhabern.

Die Namen werden nur verwendet, um den Inhalt des Images zu beschreiben. Dies ist ein unabhängiges Community-Projekt. Es ist
nicht mit SPX Graphics, der OpenJS Foundation oder dem Alpine-Linux-Projekt verbunden und wird von ihnen weder unterstützt noch
gefördert. Die kommerziellen SPX-Ausgaben und ihre Funktionen sind nicht Teil dieses Images.

## Haftungsausschluss

Das Image wird ohne jede Gewährleistung bereitgestellt, wie in der [MIT-Lizenz](../../LICENSE) und den Lizenzen der enthaltenen
Programme beschrieben.
