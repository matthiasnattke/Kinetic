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
   - Preis: einmaliger Kauf (Basisland Deutschland; der Betrag steht nur in App Store Connect), Familienfreigabe. Kategorie: Produktivität
     (zweite: Bildung). Der Download auf GitHub bleibt kostenlos.
   - **Vor der Genehmigung:** unter „Preise und Verfügbarkeit“ → „App-Verteilungsmethoden“ → „Öffentlich“ den Punkt
     „In Apple School Manager einen reduzierten Preis für Mengeneinkäufe anbieten“ wählen (halber Preis ab 20 Lizenzen).
     Vorher muss ein Build hochgeladen sein, nach der Genehmigung geht es nicht mehr
     ([Apple](https://developer.apple.com/de/support/volume-purchase-and-custom-apps/)).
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
- `AppStore/screenshots/<Sprache>/` – Galerie aus sechs Bildern (2880 × 1800), als ein Streifen gestaltet:
  Formen liegen auf den Schnittkanten, hell und dunkel wechseln sich ab. Überschriften in
  `AppStore/headlines.json` (wo möglich Text der App).
- `AppStore/previews/<Sprache>.mp4` – App-Vorschau (1920 × 1080, 26,5 s, H.264, stille Tonspur), nur echte
  Aufnahmen der App mit Überschriften.
- Alles neu erzeugen (braucht „Bildschirmaufnahme“ fürs Terminal, dauert pro Sprache gut eine Minute):
  ```bash
  Scripts/appstore-capture.sh de en ar …          # Fotos und Clips je Sprache
  python3 Scripts/appstore-check-clips.py         # zeigt Clips, die nicht die richtige Seite zeigen
  python3 Scripts/appstore-screenshots.py         # Galerien
  python3 Scripts/appstore-video.py               # Videos
  ```
  Die Clips filmt `Scripts/record-window.swift` direkt aus dem Fenster (ScreenCaptureKit): ohne Mauszeiger
  und unabhängig davon, was gerade davor liegt. Überschriften setzt `Scripts/render-titles.swift` mit Core
  Text, damit Arabisch, Hebräisch, Thai und CJK richtig erscheinen.
  Im Repository liegen nur `de` und `en`; die übrigen Sprachen und die Videos sind zu groß und lassen sich
  jederzeit neu erzeugen.
- `docs/screenshots/<Sprache>/` – Bilder für README und Projektseite; `Scripts/screenshots.sh de en`
  nimmt alle Seiten der Einführung und alle Einstellungsreiter neu auf (braucht die Erlaubnis
  „Bildschirmaufnahme“ fürs Terminal).
- `AppStore/README.md` – Hinweise für die App-Prüfung (Englisch), in App Store Connect unter
  „App Review Information → Notes“ eintragen.

## Was in der App-Store-Version anders ist

- Läuft in der Sandbox: `Resources/Kinetic-AppStore.entitlements`.
- SpaceMouse nur ohne 3Dconnexion-Treiber (direkt per HID).
- Keine Erkennung fremder Touch-Treiber; die Anleitung steht in der Hilfe auf der Projektseite.
