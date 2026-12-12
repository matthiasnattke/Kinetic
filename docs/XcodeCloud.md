# Xcode Cloud: dev → beta → main

Die drei Branches auf GitHub sind drei Stufen. Xcode Cloud prüft und baut jede Stufe, geschoben wird mit
`Scripts/promote.sh` – nur weiter, wenn Xcode Cloud den Stand grün gemeldet hat.

| Branch | Wer schreibt | Xcode Cloud | Ergebnis |
|---|---|---|---|
| `dev` | jeder Commit | Workflow **Dev**: Tests | grüner oder roter Haken am Commit auf GitHub |
| `beta` | `Scripts/promote.sh beta` | Workflow **Beta**: Tests + Archiv | TestFlight, interne Tester |
| `main` | `Scripts/promote.sh main` | Workflow **Release**: Tests + Archiv | TestFlight extern; von hier aus in App Store Connect zur Prüfung einreichen |
| `main` | (derselbe Push) | Workflow **GitHub**: Archiv mit Developer ID | beglaubigtes `Kinetic.dmg` und `Kinetic.zip` am GitHub-Release `v<Version>` |

Der Workflow **GitHub** baut die Download-Version: ohne Sandbox, mit Erlaubnis für den SpaceMouse-Treiber
(`Resources/Kinetic.entitlements`). Gibt es den Release `v<Version>` noch nicht, legt er ihn als Entwurf an –
veröffentlichen von Hand auf GitHub. Gibt es ihn schon, ersetzt er DMG, ZIP und Notizen und setzt den Tag
auf den neuen Commit. `Scripts/release.sh --publish` macht dasselbe lokal und bleibt als Notweg.

## Aufbau im Repo

- `Xcode/Kinetic.xcodeproj` – App-Projekt für Xcode Cloud. Es nimmt die Quellen direkt aus `Sources/Kinetic`
  und `Tests/KineticCoreTests` (synchronisierte Ordner: neue Dateien sind ohne Projektpflege dabei) und
  `KineticCore` als lokales Swift-Paket. Schema **Kinetic App** (Bauen, Testen, Archivieren).
  Das Swift-Paket und alle Skripte unter `Scripts/` funktionieren unverändert daneben.
- `Xcode/ci_scripts/ci_pre_xcodebuild.sh` – setzt beim Archivieren die Build-Nummer von Xcode Cloud ein;
  im Workflow GitHub tauscht es außerdem die Entitlements gegen die der Download-Version.
- `Xcode/ci_scripts/ci_post_xcodebuild.sh` – „Was soll getestet werden?“ für TestFlight aus dem obersten
  Abschnitt von `CHANGELOG.md` und `CHANGELOG.en.md`; im Workflow GitHub ruft es danach
  `github-release.sh` auf.
- `Xcode/ci_scripts/github-release.sh` – beglaubigt die von Xcode Cloud mit Developer ID signierte App,
  packt DMG und ZIP und lädt sie zum GitHub-Release hoch.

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

| | Dev | Beta | Release | GitHub |
|---|---|---|---|---|
| Startbedingung | Branch-Änderungen: `dev` | Branch-Änderungen: `beta` | Branch-Änderungen: `main` | Branch-Änderungen: `main` |
| Aktionen | Test (macOS) | Test, Archiv (macOS) | Test, Archiv (macOS) | Archiv (macOS) |
| Archiv: Verteilung | – | TestFlight (nur interne Tests) | App Store Connect | Ohne |
| Nachaktion | – | – (TestFlight-Gruppe intern, sobald es eine gibt) | TestFlight (externe Tests), Public Beta | – |
| Umgebung | – | – | – | geheim: `GITHUB_TOKEN`, `NOTARY_APPLE_ID`, `NOTARY_PASSWORD` |

Für den Workflow **GitHub** (Werte nur in App Store Connect eintragen, nie ins Repo):

- `GITHUB_TOKEN`: auf GitHub → Settings → Developer settings → Fine-grained tokens, nur Repository
  `matthiasnattke/Kinetic`, Berechtigung *Contents: Read and write*, Ablaufdatum nach Wahl.
- `NOTARY_APPLE_ID` und `NOTARY_PASSWORD`: Apple-ID und ein eigenes App-spezifisches Passwort von
  account.apple.com (wie beim lokalen Profil `kinetic-notary`).

Im Workflow alle drei als **Geheim** markieren. Läuft der Token ab, schlägt nur der Upload fehl; die
Meldung steht im Log von `ci_post_xcodebuild`.

Optional: Startbedingung „Pull-Request-Änderungen“ mit Ziel `dev` im Workflow Dev.

## Ablauf

```bash
git push origin dev                  # Xcode Cloud testet
Scripts/promote.sh beta              # nach grünem Haken: TestFlight intern
Scripts/promote.sh main              # nach grünem Haken auf beta: Release-Kandidat
```

Ist die Version fertig: in App Store Connect den Build von `main` an die Version hängen und einreichen,
auf GitHub den Release-Entwurf `v<Version>` prüfen und veröffentlichen. DMG und ZIP hat der Workflow GitHub
schon angehängt.

Später möglich: auf GitHub Regeln für `beta` und `main` (nur Vorspulen, Xcode-Cloud-Prüfung verlangt),
sobald die Prüfungen einmal gelaufen sind und ihre Namen feststehen.
