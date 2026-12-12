#!/bin/sh
# Xcode Cloud, vor jedem xcodebuild: Beim Archivieren bekommt die App die Build-Nummer von Xcode Cloud
# (fortlaufend über alle Workflows; die nächste Nummer steht in App Store Connect → Xcode Cloud → Einstellungen).
# Die Version (CFBundleShortVersionString) bleibt, wie sie in Resources/Info.plist steht.
set -e
[ "$CI_XCODEBUILD_ACTION" = "archive" ] || exit 0
[ -n "$CI_BUILD_NUMBER" ] || exit 0
plist="${CI_PRIMARY_REPOSITORY_PATH:-$(dirname "$0")/../..}/Resources/Info.plist"
plutil -replace CFBundleVersion -string "$CI_BUILD_NUMBER" "$plist"
echo "Kinetic $(plutil -extract CFBundleShortVersionString raw "$plist") ($CI_BUILD_NUMBER) aus $CI_BRANCH"
