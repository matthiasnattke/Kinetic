#!/bin/zsh
# Baut TouchBridge.app (Release) nach build/ und signiert es.
# Signatur mit festem Zertifikat, damit macOS Eingabeüberwachung/Bedienungshilfen nach jedem Build behält.
# Eigenes Zertifikat: SIGN_IDENTITY="…" Scripts/build-app.sh   ·   Ad-hoc: SIGN_IDENTITY=- Scripts/build-app.sh
set -euo pipefail
cd "$(dirname "$0")/.."

IDENTITY="${SIGN_IDENTITY:-Apple Development}"
DERIVED=.build/xcode
APP=build/TouchBridge.app

# xcodebuild statt "swift build": auf diesem Mac stören System-Header unter /usr/local/include den SwiftPM-Compiler.
xcodebuild -scheme TouchBridge -configuration Release -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED" build -quiet

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$DERIVED/Build/Products/Release/TouchBridge" "$APP/Contents/MacOS/TouchBridge"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# App-Icon aus dem Icon-Composer-Dokument (Hell/Dunkel/Getönt/Klar + .icns für ältere Systeme)
ICON_OUT=.build/icon
rm -rf "$ICON_OUT" && mkdir -p "$ICON_OUT"
xcrun actool Resources/TouchBridge.icon --compile "$ICON_OUT" --platform macosx \
  --minimum-deployment-target 14.0 --app-icon TouchBridge \
  --output-partial-info-plist "$ICON_OUT/partial.plist" >/dev/null
cp "$ICON_OUT/Assets.car" "$ICON_OUT/TouchBridge.icns" "$APP/Contents/Resources/"
codesign --force --options runtime --timestamp=none --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"
echo "Fertig: $APP"
