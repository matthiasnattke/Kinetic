#!/bin/zsh
# Baut Kinetic zum Herunterladen außerhalb des App Stores: mit Developer ID signiert, bei Apple
# notarisiert, als DMG mit Verknüpfung zum Programme-Ordner. Die Entwickler-App unter build/ bleibt
# unberührt (eigener Ordner build/release), damit ihre Erlaubnisse erhalten bleiben.
#
# Einmalig die Zugangsdaten für die Notarisierung im Schlüsselbund ablegen (App-spezifisches Passwort
# von account.apple.com):
#   xcrun notarytool store-credentials kinetic-notary --apple-id <Apple-ID> --team-id VKR96LH2EF
#
#   Scripts/release.sh             bauen, signieren, notarisieren, prüfen
#   Scripts/release.sh --local     ohne Notarisierung, zum Ausprobieren
#   Scripts/release.sh --publish   zusätzlich GitHub-Release v<Version> als Entwurf anlegen
#
# Umgebung: RELEASE_IDENTITY (Standard „Developer ID Application“), NOTARY_PROFILE (Standard kinetic-notary)
set -euo pipefail
cd "$(dirname "$0")/.."

IDENTITY="${RELEASE_IDENTITY:-Developer ID Application}"
PROFILE="${NOTARY_PROFILE:-kinetic-notary}"
notarize=1 publish=0
for arg in "$@"; do
  case $arg in
    --local) notarize=0 ;;
    --publish) publish=1 ;;
    *) echo "Unbekannte Option: $arg" >&2; exit 2 ;;
  esac
done
if (( publish && !notarize )); then echo "--publish geht nur mit Notarisierung." >&2; exit 2; fi

VERSION=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
OUT=build/release
APP="$OUT/Kinetic.app"
DMG="$OUT/Kinetic.dmg"

if (( notarize )); then
  xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null 2>&1 || {
    echo "Keine Zugangsdaten „$PROFILE“ im Schlüsselbund – siehe Kopf dieses Skripts." >&2; exit 1; }
fi

echo "▸ Kinetic $VERSION bauen und mit „$IDENTITY“ signieren"
rm -rf "$OUT" && mkdir -p "$OUT"
APP_DIR="$OUT" SIGN_IDENTITY="$IDENTITY" SIGN_TIMESTAMP=1 UNIVERSAL=1 Scripts/build-app.sh >"$OUT/build.log" 2>&1 || {
  tail -30 "$OUT/build.log" >&2; exit 1; }
signature=$(codesign -dvv "$APP" 2>&1)
[[ $signature == *"Authority=Developer ID Application"* ]] || {
  echo "Die App ist nicht mit einer Developer ID signiert." >&2; exit 1; }

echo "▸ DMG packen"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp -R "$APP" "$stage/"
ln -s /Applications "$stage/Programme"
hdiutil create -volname "Kinetic $VERSION" -srcfolder "$stage" -fs HFS+ -format UDZO -ov "$DMG" -quiet
codesign --sign "$IDENTITY" --timestamp "$DMG"

if (( notarize )); then
  echo "▸ Bei Apple notarisieren (dauert meist ein paar Minuten)"
  xcrun notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait
  xcrun stapler staple "$DMG"
  # Das Ticket gilt auch für die App im DMG: auch die App selbst stapeln (für das ZIP)
  xcrun stapler staple "$APP"
  echo "▸ Gatekeeper prüfen"
  spctl --assess --type open --context context:primary-signature -v "$DMG"
  spctl --assess --type execute -v "$APP"
fi
ZIP="$OUT/Kinetic.zip"
ditto -c -k --keepParent "$APP" "$ZIP"

echo "▸ $DMG"
shasum -a 256 "$DMG"

if (( publish )); then
  TAG="v$VERSION"
  notes=$(mktemp)
  # Änderungen: der Abschnitt zur Version, sonst der oberste Abschnitt der CHANGELOG.md
  awk -v v="$VERSION" '
    /^## / { if (found) exit; if (index($0, v) || !first++) { found = 1; next } }
    found' CHANGELOG.md > "$notes"
  echo "▸ GitHub-Release $TAG als Entwurf anlegen"
  gh release create "$TAG" "$DMG" "$ZIP" --draft --title "Kinetic $VERSION" --notes-file "$notes" --target main
  rm -f "$notes"
  echo "Entwurf angelegt – auf GitHub prüfen und veröffentlichen."
fi
