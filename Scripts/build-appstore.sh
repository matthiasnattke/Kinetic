#!/bin/zsh
# Baut Kinetic für den Mac App Store: Universal (Apple Silicon + Intel), in der Sandbox, signiert,
# als Installer-Paket zum Hochladen (Transporter oder `xcrun altool`).
#
#   Scripts/build-appstore.sh              → build/appstore/Kinetic.pkg (Apple Distribution)
#   Scripts/build-appstore.sh --local      → build/appstore/Kinetic.app mit Entwicklungszertifikat,
#                                            zum Ausprobieren der Sandbox auf diesem Mac
#   Scripts/build-appstore.sh --upload     → Xcode-Archiv build/appstore/Kinetic.xcarchive, von Xcode
#                                            signiert (Profil automatisch) und zu App Store Connect geladen –
#                                            über das in Xcode angemeldete Konto, ohne Passwort oder API-Schlüssel
#
# Für das Paket nötig (einmalig in developer.apple.com anlegen, siehe docs/AppStore.md):
#   KINETIC_PROFILE      Pfad zum Bereitstellungsprofil „Mac App Store“ (.provisionprofile)
#   APP_IDENTITY         Standard „Apple Distribution“
#   INSTALLER_IDENTITY   Standard „3rd Party Mac Developer Installer“
set -euo pipefail
cd "$(dirname "$0")/.."

LOCAL=0 UPLOAD=0
[[ "${1:-}" == "--local" ]] && LOCAL=1
[[ "${1:-}" == "--upload" ]] && UPLOAD=1
TEAM_ID=${TEAM_ID:-VKR96LH2EF}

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

if (( UPLOAD )); then
  # Mit Entwicklungszertifikat und Sandbox-Rechten vorsignieren; beim Export ersetzt Xcode die Signatur
  # durch „Apple Distribution“ und bettet das App-Store-Profil ein.
  codesign --force --options runtime --entitlements Resources/Kinetic-AppStore.entitlements \
    --timestamp=none --sign "Apple Development" "$APP"
  ARCHIVE="$OUT/Kinetic.xcarchive"
  mkdir -p "$ARCHIVE/Products/Applications" "$ARCHIVE/dSYMs"
  mv "$APP" "$ARCHIVE/Products/Applications/"
  # Debug-Symbole mitgeben, damit App Store Connect Absturzberichte lesbar machen kann
  cp -R "$DERIVED/Build/Products/Release/Kinetic.dSYM" "$ARCHIVE/dSYMs/Kinetic.app.dSYM"
  version=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
  build=$(plutil -extract CFBundleVersion raw Resources/Info.plist)
  cat > "$ARCHIVE/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>ApplicationProperties</key><dict>
    <key>ApplicationPath</key><string>Applications/Kinetic.app</string>
    <key>Architectures</key><array><string>arm64</string><string>x86_64</string></array>
    <key>CFBundleIdentifier</key><string>de.nattke.Kinetic</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>$build</string>
    <key>SigningIdentity</key><string>Apple Development</string>
    <key>Team</key><string>$TEAM_ID</string>
  </dict>
  <key>ArchiveVersion</key><integer>2</integer>
  <key>CreationDate</key><date>$(date -u +%Y-%m-%dT%H:%M:%SZ)</date>
  <key>Name</key><string>Kinetic</string>
  <key>SchemeName</key><string>Kinetic</string>
</dict></plist>
PLIST
  cat > "$OUT/ExportOptions.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>signingStyle</key><string>automatic</string>
  <key>teamID</key><string>$TEAM_ID</string>
  <key>manageAppVersionAndBuildNumber</key><false/>
  <key>uploadSymbols</key><false/>
</dict></plist>
PLIST
  [[ -n ${ARCHIVE_ONLY:-} ]] && { echo "Archiv: $ARCHIVE"; exit 0; }
  xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist "$OUT/ExportOptions.plist" \
    -exportPath "$OUT/export" -allowProvisioningUpdates
  echo "Hochgeladen: Kinetic $version ($build) – in App Store Connect unter TestFlight sichtbar, sobald verarbeitet."
  exit 0
fi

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
