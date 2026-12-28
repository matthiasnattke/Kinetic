#!/bin/zsh
# Baut Kinetic.app (Release) nach build/ und signiert es.
# Signatur mit festem Zertifikat, damit macOS Eingabeüberwachung/Bedienungshilfen nach jedem Build behält.
# Eigenes Zertifikat: SIGN_IDENTITY="…" Scripts/build-app.sh   ·   Ad-hoc: SIGN_IDENTITY=- Scripts/build-app.sh
# Für Release-Builds (Scripts/release.sh): APP_DIR=<Ordner> und SIGN_TIMESTAMP=1 (sicherer Zeitstempel).
set -euo pipefail
cd "$(dirname "$0")/.."

IDENTITY="${SIGN_IDENTITY:-Apple Development}"
DERIVED=.build/xcode
APP="${APP_DIR:-build}/Kinetic.app"
TIMESTAMP=--timestamp=none
[[ "${SIGN_TIMESTAMP:-0}" == 1 ]] && TIMESTAMP=--timestamp

# xcodebuild statt "swift build": auf diesem Mac stören System-Header unter /usr/local/include den SwiftPM-Compiler.
# UNIVERSAL=1: Apple Silicon und Intel (für Releases); sonst nur die Architektur dieses Macs
if [[ "${UNIVERSAL:-0}" == 1 ]]; then
  DERIVED=.build/xcode-universal
  xcodebuild -scheme Kinetic -configuration Release -destination 'generic/platform=macOS' \
    -derivedDataPath "$DERIVED" ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build -quiet
else
  xcodebuild -scheme Kinetic -configuration Release -destination 'platform=macOS' \
    -derivedDataPath "$DERIVED" build -quiet
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$DERIVED/Build/Products/Release/Kinetic" "$APP/Contents/MacOS/Kinetic"
cp Resources/Info.plist "$APP/Contents/Info.plist"
# Modellprofile der Tafeln
mkdir -p "$APP/Contents/Resources/Profiles"
cp Profiles/*.json "$APP/Contents/Resources/Profiles/"
cp Resources/PrivacyInfo.xcprivacy "$APP/Contents/Resources/"
# Übersetzungen: aus dem String-Katalog werden <Sprache>.lproj-Ordner
xcrun xcstringstool compile Resources/Localizable.xcstrings --output-directory "$APP/Contents/Resources"

# App-Icon aus dem Icon-Composer-Dokument (Hell/Dunkel/Getönt/Klar + .icns für ältere Systeme)
ICON_OUT="$PWD/.build/icon"  # absolut: der actool-Dienst läuft womöglich in einem anderen Ordner
rm -rf "$ICON_OUT" && mkdir -p "$ICON_OUT"
xcrun actool "$PWD/Resources/Kinetic.icon" --compile "$ICON_OUT" --platform macosx \
  --minimum-deployment-target 14.0 --app-icon Kinetic \
  --output-partial-info-plist "$ICON_OUT/partial.plist" >/dev/null
cp "$ICON_OUT/Assets.car" "$ICON_OUT/Kinetic.icns" "$APP/Contents/Resources/"
codesign --force --options runtime --entitlements Resources/Kinetic.entitlements "$TIMESTAMP" --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"
echo "Fertig: $APP"
