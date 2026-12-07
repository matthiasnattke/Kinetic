#!/bin/zsh
# Baut Kinetic.app (Release) nach build/ und signiert es.
# Signatur mit festem Zertifikat, damit macOS Eingabeüberwachung/Bedienungshilfen nach jedem Build behält.
# Eigenes Zertifikat: SIGN_IDENTITY="…" Scripts/build-app.sh   ·   Ad-hoc: SIGN_IDENTITY=- Scripts/build-app.sh
set -euo pipefail
cd "$(dirname "$0")/.."

IDENTITY="${SIGN_IDENTITY:-Apple Development}"
DERIVED=.build/xcode
APP=build/Kinetic.app

# xcodebuild statt "swift build": auf diesem Mac stören System-Header unter /usr/local/include den SwiftPM-Compiler.
xcodebuild -scheme Kinetic -configuration Release -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED" build -quiet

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
ICON_OUT=.build/icon
rm -rf "$ICON_OUT" && mkdir -p "$ICON_OUT"
xcrun actool Resources/Kinetic.icon --compile "$ICON_OUT" --platform macosx \
  --minimum-deployment-target 14.0 --app-icon Kinetic \
  --output-partial-info-plist "$ICON_OUT/partial.plist" >/dev/null
cp "$ICON_OUT/Assets.car" "$ICON_OUT/Kinetic.icns" "$APP/Contents/Resources/"
codesign --force --options runtime --entitlements Resources/Kinetic.entitlements --timestamp=none --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"
echo "Fertig: $APP"
