# Kinetic

_Früher „TouchBridge“ (kurz auch „Gestenwerk“ und „Kinetik“). Einstellungen und Kalibrierung der alten Versionen übernimmt Kinetic beim ersten Start._

**Touch-Displays am Mac so bedienen, wie man es vom Trackpad kennt – und sauber darauf schreiben.**

Kinetic ist eine kleine Menüleisten-App für macOS. Sie liest ein USB-Touch-Display direkt über die
HID-Schnittstelle von macOS und macht daraus Mac-typische Eingaben: Klicken, Ziehen, Rechtsklick,
Scrollen mit Schwung – und einen Zeichenmodus, in dem jeder Strich sofort und mit Druck ankommt
(z. B. in Miro).

Entstanden als Ersatz für den UPDD-Treiber, mit dem Samsung seine Touch-Displays für den Mac ausliefert.
Kinetic baut nur auf dem offenen USB-HID-Standard und öffentlichen Apple-Schnittstellen auf;
es enthält keinen Code und keine Analyse von UPDD.

**Status:** Prototyp 0.1 – erprobt mit Samsung „Touch Signage (S)“, USB 04E8:20A6.

## Was die App kann

- **Automatisch (Standard)** – das Display meldet Stift und Finger mit unterschiedlicher Kontaktbreite:
  der Stift zeichnet sofort, Finger bedienen wie ein Trackpad, die aufliegende Hand stört keinen Strich
- **Kalibrieren** – 5 Zielkreuze antippen (Finger oder Stift), danach Restabweichung im Menü
- **Nur bedienen – wie ein Trackpad**
  - Tippen = Klick, zweimal tippen = Doppelklick
  - Ziehen = Klicken und Ziehen (startet dort, wo der Finger aufgesetzt hat)
  - Halten = Rechtsklick, mit zwei Fingern tippen = Rechtsklick
  - Mit zwei Fingern ziehen = Scrollen mit Schwung und Gummiband-Effekt wie beim Trackpad
- **Nur zeichnen** – auch Finger zeichnen
  - Kein Warten auf Gesten: Der Strich beginnt beim ersten Kontakt
  - Ereignisse als Grafiktablett-Stift mit Druck – Browser melden „pen“ mit Druckstärke
  - Handballen (große Kontaktfläche) wird ignoriert, ein zweiter Finger unterbricht keinen Strich
- **Stift-Kanal** des Displays wird ebenfalls unterstützt (immer als Stift)
- Findet das Samsung-Display automatisch (Hersteller-Kennung „SAM“), sonst den Hauptbildschirm

Grenze von macOS: Apps kennen keine echten Touch-Eingaben. Es gibt immer genau einen Zeiger;
mit zwei Händen gleichzeitig zeichnen geht deshalb mit keinem Treiber.

## Bauen und starten

```bash
Scripts/build-app.sh
open build/Kinetic.app
```

Beim ersten Start in **Systemeinstellungen → Datenschutz & Sicherheit** erlauben:
**Eingabeüberwachung** (Display lesen) und **Bedienungshilfen** (Klicks und Scrollen erzeugen).
Die Menüleiste zeigt Knöpfe dafür, solange etwas fehlt.

UPDD und Kinetic können das Display nicht gleichzeitig benutzen:
[docs/UPDD-umschalten.md](docs/UPDD-umschalten.md).

## App-Icon

Breites digitales Flipchart im Querformat auf Rollständer (Gerätegattung wie Samsung Flip), darauf ein handgeschriebener Strich
und der schreibende Finger. Quelle ist `tools/icon_art.py`: Es erzeugt die SVG-Ebenen, das
Icon-Composer-Dokument `Resources/Kinetic.icon` und Vorschauen in `docs/icon/`.
`Scripts/build-app.sh` kompiliert es mit `actool`; macOS 26 erzeugt daraus Hell, Dunkel, Getönt und Klar,
ältere Systeme bekommen `Kinetic.icns`.

```bash
python3 tools/icon_art.py
```

![Hell, Dunkel, Getönt](docs/icon/uebersicht.png)

## Tests

```bash
xcodebuild -scheme Kinetic-Package -destination 'platform=macOS' -derivedDataPath .build/xcode test
```

Die Tests prüfen den Parser gegen den echten Descriptor des Samsung-Displays
(`Tests/KineticCoreTests/Fixtures`), das Dekodieren und Zusammensetzen der Reports, alle Gesten
beider Modi (zeitgesteuert, ohne Gerät) und die Bildschirm-Zuordnung.

## Aufbau

- `Sources/KineticCore` – reine Logik ohne Systemzugriff, vollständig getestet:
  HID-Descriptor-Parser, Touch-/Stift-Reports, Gesten-Engine, Bildschirm-Zuordnung
- `Sources/Kinetic` – Menüleisten-App: IOHIDManager, CGEvent, SwiftUI
- Details: [docs/Architektur.md](docs/Architektur.md), Gerätedaten: [docs/Samsung-04E8-20A6.md](docs/Samsung-04E8-20A6.md)

## Branches

- `dev` – Entwicklung, experimentell
- `beta` – zum Ausprobieren im Alltag
- `main` – fertiger Stand

## Lizenz

MIT (siehe `LICENSE`). Die Modellprofile in `Profiles/` sind gemeinfrei (CC0).
