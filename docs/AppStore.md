# Kinetic im Mac App Store veröffentlichen

## Einmalig vorbereiten

1. **developer.apple.com → Certificates, IDs & Profiles**
   - Identifier (App ID) `de.nattke.Kinetic` anlegen, ohne besondere Capabilities.
   - Zertifikate: **Apple Distribution** und **Mac Installer Distribution** (falls noch nicht vorhanden) erzeugen
     und per Doppelklick in den Schlüsselbund laden.
   - Bereitstellungsprofil **Mac App Store Connect** für `de.nattke.Kinetic` mit dem Apple-Distribution-Zertifikat
     erzeugen und laden (z. B. nach `~/Developer/Kinetic_AppStore.provisionprofile`).
2. **App Store Connect → Apps → +** – neue macOS-App
   - Name: siehe `AppStore/metadata/de-DE.json` („Kinetic – Touch für Tafeln“; ist ein Name vergeben, einen
     anderen Zusatz wählen), Primärsprache Deutsch, Bundle-ID `de.nattke.Kinetic`, SKU z. B. `kinetic-mac`.
   - Preis: kostenlos. Kategorie: Produktivität (zweite: Bildung).
   - App-Datenschutz: „Es werden keine Daten erfasst“.
   - Datenschutz-URL, Support-URL, Marketing-URL: aus den Metadaten.

## Bauen und hochladen

Vor jeder Version in `Resources/Info.plist` `CFBundleShortVersionString` (z. B. 1.0.1) und `CFBundleVersion`
(fortlaufend: 2, 3, …) erhöhen.

```bash
KINETIC_PROFILE=~/Developer/Kinetic_AppStore.provisionprofile Scripts/build-appstore.sh
```

Ergebnis: `build/appstore/Kinetic.pkg` (Universal: Apple Silicon und Intel, Sandbox, signiert).
Hochladen mit der App **Transporter** (Paket hineinziehen) oder per `xcrun altool --upload-app`.

Sandbox vorher auf diesem Mac ausprobieren (Entwicklungszertifikat, kein Profil nötig):

```bash
Scripts/build-appstore.sh --local && open build/appstore/Kinetic.app
```

## Texte und Bilder

- `AppStore/metadata/<Sprache>.json` – Name, Untertitel, Werbetext, Beschreibung, Stichwörter je Sprache
  (die Codes entsprechen denen in App Store Connect).
- `AppStore/screenshots/` – Bildschirmfotos 2880 × 1800.
- `docs/screenshots/<Sprache>/` – Bilder für README und Projektseite; `Scripts/screenshots.sh de en`
  nimmt alle Seiten der Einführung und alle Einstellungsreiter neu auf (braucht die Erlaubnis
  „Bildschirmaufnahme“ fürs Terminal).
- `AppStore/README.md` – Hinweise für die App-Prüfung (Englisch), in App Store Connect unter
  „App Review Information → Notes“ eintragen.

## Was in der App-Store-Version anders ist

- Läuft in der Sandbox: `Resources/Kinetic-AppStore.entitlements`.
- SpaceMouse nur ohne 3Dconnexion-Treiber (direkt per HID).
- Keine Erkennung fremder Touch-Treiber; die Anleitung steht in der Hilfe auf der Projektseite.
