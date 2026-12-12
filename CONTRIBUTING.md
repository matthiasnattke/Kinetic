# Mitmachen

Danke für dein Interesse an Kinetic! Beiträge auf Deutsch oder Englisch sind gleichermaßen willkommen.

## Fehler und Ideen

Bitte als Issue melden, mit macOS-Version, Display-Modell (USB-Kennung, z. B. 04E8:20A6) und was passiert ist.
Hilfreich ist das Protokoll der App:

```bash
log stream --predicate 'subsystem == "de.nattke.Kinetic"' --level debug --style compact
```

## Modellprofile für weitere Displays

Läuft Kinetic mit deinem Display, teile das Profil: **Einstellungen → Kalibrierung → Profil per Mail teilen …**
legt einen Mail-Entwurf mit dem Profil als Anhang an; nach einer kurzen Prüfung kommt es nach `Profiles/`
(Format und Regeln: [Profiles/README.md](Profiles/README.md)). Profile sind gemeinfrei (CC0).

## Übersetzungen

Die meisten Sprachen sind maschinell übersetzt. Korrekturen von Muttersprachlern helfen sehr:
[docs/Uebersetzen.md](docs/Uebersetzen.md).

## Code

- Logik gehört nach `Sources/KineticCore` und bekommt Tests (Swift Testing); die App (`Sources/Kinetic`) bleibt dünn.
- Vor dem Pull Request: Tests laufen lassen und `Scripts/build-app.sh` bauen.
- Pull Requests gegen `dev`. Von dort geht es über `beta` (TestFlight) nach `main` (Release); Xcode Cloud
  prüft jede Stufe – siehe [docs/XcodeCloud.md](docs/XcodeCloud.md).
- Mit deinem Beitrag stimmst du zu, dass er unter der MIT-Lizenz steht.
