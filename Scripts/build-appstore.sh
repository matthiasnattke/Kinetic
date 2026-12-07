#!/bin/zsh
# Baut Kinetic für den Mac App Store: Universal (Apple Silicon + Intel), in der Sandbox, signiert,
# als Installer-Paket zum Hochladen (Transporter oder `xcrun altool`).
#
#   Scripts/build-appstore.sh              → build/appstore/Kinetic.pkg (Apple Distribution)
#   Scripts/build-appstore.sh --local      → build/appstore/Kinetic.app mit Entwicklungszertifikat,
#                                            zum Ausprobieren der Sandbox auf diesem Mac
#
# Für das Paket nötig (einmalig in developer.apple.com anlegen, siehe docs/AppStore.md):
#   KINETIC_PROFILE      Pfad zum Bereitstellungsprofil „Mac App Store“ (.provisionprofile)
#   APP_IDENTITY         Standard „Apple Distribution“
#   INSTALLER_IDENTITY   Standard „3rd Party Mac Developer Installer“
set -euo pipefail
cd "$(dirname "$0")/.."

LOCAL=0
[[ "${1:-}" == "--local" ]] && LOCAL=1

OUT=build/appstore
APP="$OUT/Kinetic.app"
DERIVED=.build/xcode-appstore

xcodebuild -scheme Kinetic -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$DERIVED" ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build -quiet

rm -rf "$OUT"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Profiles"
cp "$DERIVED/Build/Products/Release/Kinetic" "$APP/Contents/MacOS/Kinetic"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Profiles/*.json "$APP/Contents/Resources/Profiles/"
cp Resources/PrivacyInfo.xcprivacy "$APP/Contents/Resources/"
# Übersetzungen: aus dem String-Katalog werden <Sprache>.lproj-Ordner
xcrun xcstringstool compile Resources/Localizable.xcstrings --output-directory "$APP/Contents/Resources"

ICON_OUT=.build/icon
rm -rf "$ICON_OUT" && mkdir -p "$ICON_OUT"
xcrun actool Resources/Kinetic.icon --compile "$ICON_OUT" --platform macosx \
  --minimum-deployment-target 14.0 --app-icon Kinetic \
  --output-partial-info-plist "$ICON_OUT/partial.plist" >/dev/null
cp "$ICON_OUT/Assets.car" "$ICON_OUT/Kinetic.icns" "$APP/Contents/Resources/"

lipo -info "$APP/Contents/MacOS/Kinetic"

if (( LOCAL )); then
  codesign --force --options runtime --entitlements Resources/Kinetic-AppStore.entitlements \
    --timestamp=none --sign "${APP_IDENTITY:-Apple Development}" "$APP"
  codesign --verify --strict "$APP"
  echo "Fertig (Sandbox, lokal): $APP"
  exit 0
fi

: "${KINETIC_PROFILE:?Pfad zum Bereitstellungsprofil fehlt: KINETIC_PROFILE=… Scripts/build-appstore.sh}"
cp "$KINETIC_PROFILE" "$APP/Contents/embedded.provisionprofile"
codesign --force --options runtime --entitlements Resources/Kinetic-AppStore.entitlements \
  --sign "${APP_IDENTITY:-Apple Distribution}" "$APP"
codesign --verify --strict "$APP"
productbuild --component "$APP" /Applications \
  --sign "${INSTALLER_IDENTITY:-3rd Party Mac Developer Installer}" "$OUT/Kinetic.pkg"
echo "Fertig: $OUT/Kinetic.pkg – hochladen mit Transporter oder:"
echo "  xcrun altool --upload-app -f $OUT/Kinetic.pkg -t macos --apiKey … --apiIssuer …"
