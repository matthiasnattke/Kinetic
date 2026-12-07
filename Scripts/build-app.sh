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
codesign --force --options runtime --timestamp=none --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"
echo "Fertig: $APP"
