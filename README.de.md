# Kinetic

**Touch-Displays am Mac so bedienen, wie man es vom Trackpad kennt – und sauber darauf schreiben.**

<p align="center">
  <a href="https://github.com/matthiasnattke/Kinetic/releases/latest/download/Kinetic.dmg"><img src="https://img.shields.io/badge/Herunterladen-Kinetic.dmg-1F5FBF?style=for-the-badge&logo=apple&logoColor=white" alt="Herunterladen Kinetic.dmg"></a>
  <a href="https://github.com/matthiasnattke/Kinetic/releases/latest"><img src="https://img.shields.io/github/v/release/matthiasnattke/Kinetic?style=for-the-badge&label=Release" alt="Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/matthiasnattke/Kinetic?style=for-the-badge" alt="License"></a>
  <a href="https://buymeacoffee.com/couch"><img src="https://img.shields.io/badge/Buy%20me%20a-coffee-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy me a coffee"></a>
</p>

[English](README.md) · [Projektseite](https://couch-blog.de/projekte/kinetic/)

Kinetic ist eine kleine Menüleisten-App für macOS. Sie liest ein USB-Touch-Display direkt über die
HID-Schnittstelle von macOS und macht daraus Mac-typische Eingaben: Klicken, Ziehen, Rechtsklick, Scrollen
mit Schwung, Zoomen und Drehen – und einen Stift, der sofort und sauber schreibt. Gedacht für digitale
Tafeln und Flipcharts in Schule, Hochschule und Besprechungsraum.

Kinetic baut nur auf dem offenen USB-HID-Standard und öffentlichen Apple-Schnittstellen auf. Es braucht keine
Treibererweiterung: Installieren heißt App kopieren, Entfernen heißt App löschen.

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/de/onboarding-1-dark.webp"><img src="docs/screenshots/de/onboarding-1.webp" alt="Kinetic-Einführung: „Die Tafel wird zum Mac.“" width="820"></picture></p>

## Was Kinetic kann

**Finger – wie ein Trackpad**
- Tippen = Klick, zweimal tippen = Doppelklick, Halten oder zwei Finger tippen = Rechtsklick
- Ziehen = Klicken und Ziehen, beginnend genau am Aufsetzpunkt
- Zwei Finger schieben = Scrollen mit Schwung und Gummiband-Effekt
- Zwei Finger auseinander = Zoomen, zwei Finger drehen = Drehen (z. B. Karten, Vorschau, Miro)

**Stift und Hand**
- Kinetic unterscheidet an der Kontaktbreite feines und breites Stiftende, Finger und flache Hand
- Für jedes Stiftende einstellbar: schreiben, radieren oder bedienen
- Die flache Hand wischt weg wie ein Schwamm; aufgelegt stört sie keinen Strich
- In Miro und Goodnotes schaltet Kinetic zum Radieren per Tastenkürzel auf den Radiergummi um
- Striche kommen als Grafiktablett-Ereignisse mit Druck an – Browser melden `pointerType: "pen"`

**Modi** (Menüleiste)
- *Automatisch* (Standard) – der Stift zeichnet sofort, Finger bedienen
- *Nur bedienen* – alles wie ein Trackpad
- *Nur zeichnen* – auch Finger zeichnen

**Genau auf den Punkt**
- Kalibrierung mit fünf Zielkreuzen, gespeichert für jede einzelne Tafel
- Modellprofile bringen für bekannte Displays Kontaktbreiten und eine Grundkalibrierung mit
  ([Profiles/](Profiles/README.md))

**Lernen, was geht**
- Eine Einführung führt durch Erlaubnisse, Verbindung, Kalibrierung, Stift und Gesten
- Übungsfelder für Stift, Hand und jede Geste – mit einem kleinen Bauhaus-Rätsel
- Animierte Kurzanleitungen für alle Gesten

**Barrierefreiheit**
- *Einfacher Modus*: große Knöpfe, wenig Text; ein Finger tippt und blättert, mehr nicht
- Alle Fenster mit VoiceOver und Tastatur bedienbar; *Mit dem Finger erkunden* bewegt nur den Zeiger,
  zweimal tippen klickt
- *Ruhige Hand*, einstellbare Haltezeit, drei Schriftgrößen; folgt den macOS-Einstellungen für Kontrast,
  Transparenz und Bewegung

**SpaceMouse**
- Die Kappe scrollt, zoomt und dreht, die Tasten schalten Kinetic (Modus, Touch an/aus, Kalibrieren …)
- Mit installiertem 3Dconnexion-Treiber meldet Kinetic sich dort an und gibt die SpaceMouse in
  3D-Programmen frei; ohne Treiber liest Kinetic sie direkt
- Ein gewanderter Nullpunkt der Kappe wird automatisch abgeglichen

**Hilfe bei Unverträglichkeiten**
- Belegt ein anderer Touch-Treiber das Display, erkennt Kinetic das und zeigt, wie man ihn ausschaltet
  ([Anleitung](docs/Anderen-Treiber-ausschalten.md))

**Sprachen:** Deutsch, Englisch und alle weiteren Sprachen des App Stores sowie alle EU-Amtssprachen.

Grenze von macOS: Apps kennen keine echten Touch-Eingaben. Es gibt immer genau einen Zeiger; mit zwei Händen
gleichzeitig zeichnen geht deshalb mit keinem Treiber.

## Bilder

Kinetic führt direkt an der Tafel durch die Einrichtung – große Flächen zum Antippen, Bauhaus-Farben, ein Schritt pro Seite.

<table>
<tr><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/de/onboarding-2-dark.webp"><img src="docs/screenshots/de/onboarding-2.webp" alt="Zwei Erlaubnisse, einmal freigeben"></picture><br><sub>Zwei Erlaubnisse, einmal freigeben</sub></td><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/de/onboarding-4-dark.webp"><img src="docs/screenshots/de/onboarding-4.webp" alt="Kalibrierung und Übungstafel im Bauhaus-Stil"></picture><br><sub>Kalibrierung und Übungstafel im Bauhaus-Stil</sub></td></tr>
<tr><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/de/onboarding-5-dark.webp"><img src="docs/screenshots/de/onboarding-5.webp" alt="Jede Geste einmal ausprobieren"></picture><br><sub>Jede Geste einmal ausprobieren</sub></td><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/de/onboarding-6-dark.webp"><img src="docs/screenshots/de/onboarding-6.webp" alt="Feines Ende schreibt, breites radiert"></picture><br><sub>Feines Ende schreibt, breites radiert</sub></td></tr>
<tr><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/de/onboarding-7-dark.webp"><img src="docs/screenshots/de/onboarding-7.webp" alt="Alles, was die Tafel versteht"></picture><br><sub>Alles, was die Tafel versteht</sub></td><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/de/onboarding-8-dark.webp"><img src="docs/screenshots/de/onboarding-8.webp" alt="Auch die SpaceMouse macht mit"></picture><br><sub>Auch die SpaceMouse macht mit</sub></td></tr>
<tr><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/de/settings-gestures-dark.webp"><img src="docs/screenshots/de/settings-gestures.webp" alt="Einstellungen: Gesten mit Übungsfeld"></picture><br><sub>Einstellungen: Gesten mit Übungsfeld</sub></td><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/de/settings-pen-hand-dark.webp"><img src="docs/screenshots/de/settings-pen-hand.webp" alt="Einstellungen: Stift und Hand"></picture><br><sub>Einstellungen: Stift und Hand</sub></td></tr>
<tr><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/de/settings-calibration-dark.webp"><img src="docs/screenshots/de/settings-calibration.webp" alt="Einstellungen: Kalibrierung und Modellprofil"></picture><br><sub>Einstellungen: Kalibrierung und Modellprofil</sub></td><td width="50%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/de/settings-spacemouse-dark.webp"><img src="docs/screenshots/de/settings-spacemouse.webp" alt="Einstellungen: SpaceMouse"></picture><br><sub>Einstellungen: SpaceMouse</sub></td></tr>
</table>

## Voraussetzungen

- macOS 14 oder neuer
- Ein Touch-Display, das sich per USB als Standard-Multitouch-Gerät (HID-Digitizer) meldet.
  Erprobt mit Samsung „Touch Signage (S)“, USB 04E8:20A6 ([Gerätedaten](docs/Samsung-04E8-20A6.md)).
- Erlaubnisse in **Systemeinstellungen → Datenschutz & Sicherheit**: **Eingabeüberwachung** (Display lesen)
  und **Bedienungshilfen** (Klicks und Gesten erzeugen). Die Einführung führt dorthin.

## Installieren

- **Herunterladen** – [Kinetic.dmg](https://github.com/matthiasnattke/Kinetic/releases/latest/download/Kinetic.dmg)
  aus der [neuesten Version](https://github.com/matthiasnattke/Kinetic/releases/latest): mit Developer ID signiert
  und von Apple notarisiert. Öffnen und Kinetic in „Programme“ ziehen. Das ist die volle Version
  (3Dconnexion-Treiber, Erkennung anderer Touch-Treiber). Der Download ist kostenlos – wenn dir Kinetic
  hilft, freue ich mich über einen [Kaffee](https://buymeacoffee.com/couch).
- **Mac App Store** – sobald verfügbar, als einmaliger Kauf ohne Abo, mit Familienfreigabe. Schulen und
  Hochschulen zahlen ab 20 Lizenzen die Hälfte, gekauft über den Apple School Manager. Den aktuellen Preis zeigt
  der App Store. Du bezahlst dort für die bequeme Installation und automatische Updates und unterstützt die
  Entwicklung. Diese Version läuft in Apples Sandbox und kann etwas weniger als der kostenlose Download: Die
  SpaceMouse funktioniert nur ohne den 3Dconnexion-Treiber, andere Touch-Treiber erkennt sie nicht.
- **Selbst bauen** – siehe unten. Diese Version kann zusätzlich den 3Dconnexion-Treiber nutzen und andere
  Touch-Treiber erkennen.

## Bauen und starten

```bash
Scripts/build-app.sh
open build/Kinetic.app
```

Das Skript baut mit `xcodebuild` (Release), setzt Icon, Modellprofile und Übersetzungen ein und signiert mit
dem Zertifikat „Apple Development“ – so behält macOS die Erlaubnisse nach jedem Build. Anderes Zertifikat:
`SIGN_IDENTITY="…" Scripts/build-app.sh`, ohne Zertifikat: `SIGN_IDENTITY=- Scripts/build-app.sh`.

Zum Herunterladen (DMG, notarisiert, GitHub-Release): [docs/Release.md](docs/Release.md).
Für den Mac App Store: [docs/AppStore.md](docs/AppStore.md).

## Tests

```bash
xcodebuild -scheme Kinetic-Package -destination 'platform=macOS' -derivedDataPath .build/xcode test
```

Die Tests prüfen den Descriptor-Parser gegen den echten Descriptor des Samsung-Displays, das Dekodieren und
Zusammensetzen der Reports, alle Gesten aller Modi (zeitgesteuert, ohne Gerät), Bildschirm-Zuordnung,
Kalibrierung, Modellprofile, die Erkennung anderer Treiber und die SpaceMouse-Logik.

## Aufbau

- `Sources/KineticCore` – reine Logik ohne Systemzugriff, vollständig getestet
- `Sources/Kinetic` – Menüleisten-App: IOHIDManager, CGEvent, SwiftUI
- `Profiles/` – Modellprofile (JSON, gemeinfrei)
- `Resources/` – Info.plist, Icon, String-Katalog, Entitlements, Datenschutz-Manifest
- `AppStore/` – Texte für App Store Connect in allen Sprachen, Hinweise für die Prüfung
- Details: [docs/Architektur.md](docs/Architektur.md) · Übersetzen: [docs/Uebersetzen.md](docs/Uebersetzen.md)

## Mitmachen

Fehler, Ideen und Modellprofile für weitere Displays sind willkommen: [CONTRIBUTING.md](CONTRIBUTING.md).

## Branches

- `dev` – Entwicklung · `beta` – zum Ausprobieren im Alltag · `main` – veröffentlichter Stand

## Lizenz

MIT ([LICENSE](LICENSE)). Die Modellprofile in `Profiles/` sind gemeinfrei (CC0).
Kinetic ist kein Produkt von Samsung, 3Dconnexion oder Apple; genannte Marken gehören ihren Inhabern.
