#!/bin/zsh
# Baut Gestenwerk.app (Release) nach build/ und signiert es.
# Signatur mit festem Zertifikat, damit macOS Eingabeüberwachung/Bedienungshilfen nach jedem Build behält.
# Eigenes Zertifikat: SIGN_IDENTITY="…" Scripts/build-app.sh   ·   Ad-hoc: SIGN_IDENTITY=- Scripts/build-app.sh
set -euo pipefail
cd "$(dirname "$0")/.."

IDENTITY="${SIGN_IDENTITY:-Apple Development}"
DERIVED=.build/xcode
APP=build/Gestenwerk.app

# xcodebuild statt "swift build": auf diesem Mac stören System-Header unter /usr/local/include den SwiftPM-Compiler.
xcodebuild -scheme Gestenwerk -configuration Release -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED" build -quiet

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$DERIVED/Build/Products/Release/Gestenwerk" "$APP/Contents/MacOS/Gestenwerk"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# App-Icon aus dem Icon-Composer-Dokument (Hell/Dunkel/Getönt/Klar + .icns für ältere Systeme)
ICON_OUT=.build/icon
rm -rf "$ICON_OUT" && mkdir -p "$ICON_OUT"
xcrun actool Resources/Gestenwerk.icon --compile "$ICON_OUT" --platform macosx \
  --minimum-deployment-target 14.0 --app-icon Gestenwerk \
  --output-partial-info-plist "$ICON_OUT/partial.plist" >/dev/null
cp "$ICON_OUT/Assets.car" "$ICON_OUT/Gestenwerk.icns" "$APP/Contents/Resources/"
codesign --force --options runtime --timestamp=none --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"
echo "Fertig: $APP"
