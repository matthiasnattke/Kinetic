# Xcode Cloud: dev → beta → main

Die drei Branches auf GitHub sind drei Stufen. Xcode Cloud prüft und baut jede Stufe, geschoben wird mit
`Scripts/promote.sh` – nur weiter, wenn Xcode Cloud den Stand grün gemeldet hat.

| Branch | Wer schreibt | Xcode Cloud | Ergebnis |
|---|---|---|---|
| `dev` | jeder Commit | Workflow **Dev**: Tests | grüner oder roter Haken am Commit auf GitHub |
| `beta` | `Scripts/promote.sh beta` | Workflow **Beta**: Tests + Archiv | TestFlight, interne Tester |
| `main` | `Scripts/promote.sh main` | Workflow **Release**: Tests + Archiv | TestFlight extern; von hier aus in App Store Connect zur Prüfung einreichen |

Der Download-Build für GitHub (Developer ID, notarisiert) bleibt lokal: `Scripts/release.sh --publish`
baut von `main` (siehe [Release.md](Release.md)).

## Aufbau im Repo

- `Xcode/Kinetic.xcodeproj` – App-Projekt für Xcode Cloud. Es nimmt die Quellen direkt aus `Sources/Kinetic`
  und `Tests/KineticCoreTests` (synchronisierte Ordner: neue Dateien sind ohne Projektpflege dabei) und
  `KineticCore` als lokales Swift-Paket. Schema **Kinetic App** (Bauen, Testen, Archivieren).
  Das Swift-Paket und alle Skripte unter `Scripts/` funktionieren unverändert daneben.
- `Xcode/ci_scripts/ci_pre_xcodebuild.sh` – setzt beim Archivieren die Build-Nummer von Xcode Cloud ein.
- `Xcode/ci_scripts/ci_post_xcodebuild.sh` – „Was soll getestet werden?“ für TestFlight aus dem obersten
  Abschnitt von `CHANGELOG.md` und `CHANGELOG.en.md`.

Lokal prüfen wie Xcode Cloud:

```bash
xcodebuild -project Xcode/Kinetic.xcodeproj -scheme "Kinetic App" test
```

## Einmalig einrichten (in Xcode)

1. `Xcode/Kinetic.xcodeproj` öffnen, Menü **Integrate → Create Workflow …** (bzw. Report-Navigator →
   Cloud). Produkt **Kinetic**, App `de.nattke.Kinetic`. Xcode fragt einmal nach dem Zugriff auf das
   GitHub-Repo `matthiasnattke/Kinetic` – in GitHub die Xcode-Cloud-App für dieses Repo erlauben.
2. **Build-Nummer:** App Store Connect → Kinetic → Xcode Cloud → Einstellungen → Build-Nummer:
   nächste Nummer **6** (bis Build 5 ist schon hochgeladen).
3. Drei Workflows anlegen. Bei allen: Umgebung *Xcode – neueste Version*, *macOS – neueste Version*,
   „Saubere Builds“ an, Schema **Kinetic App**.

| | Dev | Beta | Release |
|---|---|---|---|
| Startbedingung | Branch-Änderungen: `dev` | Branch-Änderungen: `beta` | Branch-Änderungen: `main` |
| Aktionen | Test (macOS) | Test (macOS), Archiv (macOS) | Test (macOS), Archiv (macOS) |
| Archiv: Verteilung | – | App Store Connect | App Store Connect |
| Nachaktion | – | TestFlight (interne Tests) | TestFlight (externe Tests), Gruppe nach Wahl |

Optional: Startbedingung „Pull-Request-Änderungen“ mit Ziel `dev` im Workflow Dev.

## Ablauf

```bash
git push origin dev                  # Xcode Cloud testet
Scripts/promote.sh beta              # nach grünem Haken: TestFlight intern
Scripts/promote.sh main              # nach grünem Haken auf beta: Release-Kandidat
```

Ist die Version fertig: in App Store Connect den Build von `main` an die Version hängen und einreichen;
dann `Scripts/release.sh --publish` für den Download auf GitHub.

Später möglich: auf GitHub Regeln für `beta` und `main` (nur Vorspulen, Xcode-Cloud-Prüfung verlangt),
sobald die Prüfungen einmal gelaufen sind und ihre Namen feststehen.
