# Bediener

[English](../en/operator.md) | **Deutsch**

[Startseite](../../README.md) | [Übersicht](README.md) | **Bediener** | [Administrator](administrator.md) | [Entwickler](developer.md) | [Lizenzen](licenses.md)

Diese Seite richtet sich an alle, die mit SPX Grafiken vorbereiten und ausspielen. Installation und Einstellungen des Servers
stehen auf der Seite [Administrator](administrator.md).

Die Oberfläche ist standardmäßig auf Deutsch. Soll sie für alle in einer anderen Sprache erscheinen, setzt der Administrator
`SPX_LANGUAGE`. Ohne diese Einstellung lässt sich die Sprache in SPX unter **Einstellungen** ändern.

- [SPX öffnen](#spx-öffnen)
- [Projekte, Rundowns und Vorlagen](#projekte-rundowns-und-vorlagen)
- [Renderer in OBS](#renderer-in-obs)
- [Gemeinsam arbeiten](#gemeinsam-arbeiten)
- [Fernsteuerung](#fernsteuerung)
- [Unterschiede zum Original](#unterschiede-zum-original)
- [Häufige Fragen](#häufige-fragen)

## SPX öffnen

1. Die Adresse vom Administrator öffnen, zum Beispiel `https://server.example.org/spx/`.
2. Anmelden, falls der Browser oder eine Anmeldeseite danach fragt.

Die Startseite zeigt die Projekte. Empfohlen ist ein aktueller Desktop-Browser. SPX wird mit Maus und Tastatur bedient, ein
Handy-Bildschirm ist dafür zu klein.

## Projekte, Rundowns und Vorlagen

| Begriff | Bedeutung |
|---|---|
| Projekt | Sammlung von Rundowns und die Liste der Vorlagen, die darin verwendet werden dürfen |
| Rundown | Geordnete Liste der Grafiken für eine Sendung. Jeder Eintrag ist eine Vorlage mit ihren Texten, Bildern oder Daten |
| Vorlage | HTML-Grafik, zum Beispiel eine Bauchbinde. Vorlagen sind Dateien auf dem Server, neue legt der Administrator ab |
| Ebene | Stufe, auf der eine Grafik ausgespielt wird. Grafiken auf höheren Ebenen verdecken tiefere |

Beim ersten Start wird das Beispielprojekt `MyFirstProject` mit den mitgelieferten Vorlagen angelegt. Es zeigt, wie Rundowns
aufgebaut sind, und kann später gelöscht werden.

Ausspielen in einem Rundown:

- Einen Eintrag wählen und mit **Play** einblenden, mit **Stop** ausblenden.
- **Continue** schaltet Grafiken mit mehreren Schritten weiter, zum Beispiel die nächste Zeile eines Tickers.
- Änderungen an den Texten eines Eintrags gelten beim nächsten Ausspielen.

## Renderer in OBS

Der Renderer ist die Seite, auf der die Grafiken erscheinen. Sie hat einen transparenten Hintergrund.

1. In OBS: **Quellen** → **+** → **Browser**.
2. URL: die Renderer-Adresse vom Administrator, auf dem Server selbst meist `http://127.0.0.1:5656/renderer`.
3. Breite und Höhe: `1920` × `1080` (oder `3840` × `2160`, wenn SPX auf 4K eingestellt ist).
4. **Audio über OBS steuern** einschalten, wenn Vorlagen Töne abspielen.

Der Renderer braucht keine Anmeldung. Wird er über die öffentliche Adresse mit Anmeldung geladen, muss sich auch OBS dort
anmelden können. Die direkte Adresse auf dem Server vermeidet das.

Mehrere Renderer können gleichzeitig offen sein, zum Beispiel in OBS und zur Kontrolle in einem Browserfenster. Alle zeigen
dieselben Grafiken.

Die **Vorschau** in der SPX-Oberfläche zeigt die Grafik des gewählten Eintrags, bevor sie auf Sendung geht.

## Gemeinsam arbeiten

Alle, die SPX geöffnet haben, sehen dieselben Projekte und Rundowns. Ausspielen wirkt auf alle Renderer. Vor Änderungen an
einem Rundown während einer Live-Sendung absprechen, wer bedient, und denselben Rundown nicht gleichzeitig in zwei Browsern
bearbeiten.

## Fernsteuerung

SPX lässt sich über seine HTTP-API steuern, zum Beispiel mit einem Stream Deck und Bitfocus Companion oder mit Skripten. Die
Seite `/api/v1/` der SPX-Adresse (zum Beispiel `https://server.example.org/spx/api/v1/`) listet alle Befehle mit Beispielen.

Hat der Administrator einen API-Schlüssel gesetzt, braucht jeder Aufruf diesen Schlüssel:

- `GET`: als Parameter, zum Beispiel `/api/v1/rundown/focusNext?apikey=<Schlüssel>`
- `POST`: als Feld `apikey` im JSON-Inhalt

Ein Aufruf ohne gültigen Schlüssel wird mit einem JSON-Objekt beantwortet, das `error` enthält.

Häufig verwendete Befehle:

| Befehl | Wirkung |
|---|---|
| `GET /api/v1/rundown/load?file=<Projekt>/<Rundown>` | Einen Rundown in der Oberfläche öffnen |
| `GET /api/v1/rundown/focusNext`, `/focusPrevious`, `/focusFirst`, `/focusLast` | Einen anderen Eintrag wählen |
| `GET /api/v1/item/play`, `/item/continue`, `/item/stop` | Den gewählten Eintrag abspielen, weiterschalten oder stoppen |
| `GET /api/v1/item/play/<ID>` | Einen Eintrag des geöffneten Rundowns über seine ID abspielen |
| `GET /api/v1/controlRundownItemByID?file=<Projekt>/<Rundown>&item=<ID>&command=play` | Einen Eintrag eines beliebigen Rundowns steuern |
| `POST /api/v1/directplayout` | Eine Vorlage direkt ausspielen, ohne Rundown |
| `GET /api/v1/rundown/stopAllLayers` | Alles ausblenden |

Companion hat ein Modul für SPX. Dort die Adresse des SPX-Servers eintragen, auf dem Server selbst `127.0.0.1` mit Port
`5656`.

## Unterschiede zum Original

- Alle Befehle der Control-API sind verfügbar, außer `executeScript`. Es ist auf der Seite `/api/v1/` mit einem Schloss
  markiert und antwortet mit HTTP 403, weil es Programme auf dem Server starten würde.
- SPX zeigt keine Hinweise auf neue Versionen. Updates kommen mit dem Image, siehe
  [Administrator: Updates](administrator.md#updates).
- Es gibt keine Registrierung, keine Werbung und keine Links auf die kommerziellen SPX-Ausgaben.
- Die Schaltfläche, die einen Ordner auf dem Server öffnet, ist abgeschaltet. Dateien tauscht der Administrator aus.

## Häufige Fragen

**Der Renderer in OBS bleibt leer.** Die URL der Browser-Quelle prüfen und in SPX einen Eintrag ausspielen. Nach einem
Neustart von SPX verbindet sich der Renderer von selbst wieder. Falls nicht: in OBS Rechtsklick auf die Quelle →
**Eigenschaften** → **Cache der aktuellen Seite aktualisieren**.

**Eine Grafik sieht anders aus als in der Vorschau.** Die Größe der Browser-Quelle in OBS prüfen. Sie muss zur Auflösung von
SPX passen (1920 × 1080 bei HD).

**Woher kommen neue Vorlagen?** Der Administrator legt sie auf dem Server ab, siehe
[Administrator: Daten](administrator.md#daten).

**Änderungen in den Einstellungen sind nach einem Neustart weg.** Werte, die der Administrator über die Server-Konfiguration
setzt, gewinnen bei jedem Start. Den Administrator bitten, sie dort zu ändern.
