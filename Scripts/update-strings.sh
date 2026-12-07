#!/bin/zsh
# Holt alle übersetzbaren Texte aus dem Quelltext in Resources/Localizable.xcstrings.
# Neue Texte erscheinen dort als „new“, entfernte als „stale“. Danach übersetzen (siehe docs/Uebersetzen.md).
set -euo pipefail
cd "$(dirname "$0")/.."
DERIVED=.build/xcode-loc
rm -rf "$DERIVED"
xcodebuild -scheme Kinetic -configuration Debug -destination 'platform=macOS' \
  -derivedDataPath "$DERIVED" SWIFT_EMIT_LOC_STRINGS=YES build -quiet
xcrun xcstringstool sync Resources/Localizable.xcstrings \
  --stringsdata $(find "$DERIVED" -path "*Kinetic-p.build*" -name "*.stringsdata")
echo "Aktualisiert: Resources/Localizable.xcstrings"
