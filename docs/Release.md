# Kinetic zum Herunterladen veröffentlichen

Neben dem App Store gibt es Kinetic als DMG auf GitHub: mit **Developer ID** signiert und von Apple
**notarisiert**, damit Gatekeeper die App ohne Warnung öffnet. Das ist die volle Version ohne Sandbox
(3Dconnexion-Treiber, Erkennung anderer Touch-Treiber).

Fester Link auf die jeweils neueste Version (auch für die Projektseite):
<https://github.com/matthiasnattke/Kinetic/releases/latest/download/Kinetic.dmg>

## Einmalig vorbereiten

1. Zertifikat **Developer ID Application** im Schlüsselbund (developer.apple.com → Certificates).
2. App-spezifisches Passwort auf <https://account.apple.com> erzeugen und die Zugangsdaten für die
   Notarisierung im Schlüsselbund ablegen:

   ```bash
   xcrun notarytool store-credentials kinetic-notary --apple-id <Apple-ID> --team-id VKR96LH2EF
   ```

3. `gh auth login`, falls `gh` noch nicht angemeldet ist.

## Eine Version veröffentlichen

Der Weg dev → beta → main, die App-Store-Builds und der Download für GitHub laufen über Xcode Cloud
([XcodeCloud.md](XcodeCloud.md)): Nach `Scripts/promote.sh main` hängt der Workflow GitHub das beglaubigte
DMG und ZIP an den Release `v<Version>` (neu als Entwurf).

1. In `Resources/Info.plist` `CFBundleShortVersionString` erhöhen, in `CHANGELOG.md` und
   `CHANGELOG.en.md` je einen Abschnitt `## <Version> – …` anlegen.
2. Nur wenn Xcode Cloud nicht zur Verfügung steht – lokal bauen, signieren, notarisieren und als Entwurf
   auf GitHub anlegen:

   ```bash
   Scripts/release.sh --publish
   ```

   Ergebnis: `build/release/Kinetic.dmg` (gestempelt) und ein Release-Entwurf `v<Version>` mit den
   Änderungen aus dem CHANGELOG – Englisch oben, Deutsch zum Aufklappen (`Scripts/release-notes.sh`).
   Auf GitHub prüfen und veröffentlichen. Notes eines bestehenden Release erneuern:
   `Scripts/release-notes.sh <Version> | gh release edit v<Version> --notes-file -`

Nur ausprobieren, ohne Notarisierung: `Scripts/release.sh --local`.

Die Entwickler-App unter `build/Kinetic.app` bleibt dabei unberührt – das Release wird in `build/release`
gebaut, sonst gingen die Erlaubnisse (Eingabeüberwachung, Bedienungshilfen) verloren.
