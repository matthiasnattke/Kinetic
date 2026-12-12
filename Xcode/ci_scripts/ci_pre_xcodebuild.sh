#!/bin/sh
# Xcode Cloud, vor jedem xcodebuild: Beim Archivieren bekommt die App die Build-Nummer von Xcode Cloud
# (fortlaufend über alle Workflows; die nächste Nummer steht in App Store Connect → Xcode Cloud → Einstellungen).
# Die Version (CFBundleShortVersionString) bleibt, wie sie in Resources/Info.plist steht.
#
# Workflow „GitHub“: Die Download-Version läuft ohne Sandbox und darf den SpaceMouse-Treiber von 3Dconnexion
# laden. Dafür bekommt das Archiv die Entitlements aus Resources/Kinetic.entitlements statt der App-Store-Fassung
# (nur in der Arbeitskopie von Xcode Cloud, nichts davon wird eingecheckt).
set -e
[ "$CI_XCODEBUILD_ACTION" = "archive" ] || exit 0
repo="${CI_PRIMARY_REPOSITORY_PATH:-$(dirname "$0")/../..}"
plist="$repo/Resources/Info.plist"
if [ -n "$CI_BUILD_NUMBER" ]; then
  plutil -replace CFBundleVersion -string "$CI_BUILD_NUMBER" "$plist"
fi
echo "Kinetic $(plutil -extract CFBundleShortVersionString raw "$plist") ($(plutil -extract CFBundleVersion raw "$plist")) aus ${CI_BRANCH:-?}, Workflow ${CI_WORKFLOW:-?}"
if [ "$CI_WORKFLOW" = "GitHub" ]; then
  cp "$repo/Resources/Kinetic.entitlements" "$repo/Resources/Kinetic-AppStore.entitlements"
  echo "Entitlements für die Download-Version (Developer ID, ohne Sandbox)"
fi
