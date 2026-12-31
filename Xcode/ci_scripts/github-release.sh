#!/bin/zsh
# Xcode Cloud, Workflow „GitHub“, nach dem Archivieren (aufgerufen von ci_post_xcodebuild.sh):
# Die mit Developer ID signierte App von Xcode Cloud bei Apple beglaubigen, als DMG und ZIP packen und an den
# GitHub-Release v<Version> hängen. Gibt es den Release noch nicht, entsteht er als Entwurf (veröffentlichen von
# Hand auf GitHub). Gibt es ihn schon, werden DMG, ZIP und Notizen ersetzt und der Tag rückt auf diesen Commit –
# so wie bisher bei einem neuen Build derselben Version.
#
# Geheime Umgebungsvariablen im Workflow (App Store Connect → Xcode Cloud → Workflow „GitHub“ → Umgebung):
#   GITHUB_TOKEN      Fine-grained Token, nur Repository matthiasnattke/Kinetic, Berechtigung „Contents: Read and write“
#   NOTARY_APPLE_ID   Apple-ID für die Beglaubigung
#   NOTARY_PASSWORD   App-spezifisches Passwort dieser Apple-ID (account.apple.com)
# Zum Ausprobieren auf dem Mac stattdessen NOTARY_KEYCHAIN_PROFILE=kinetic-notary, dazu CI_COMMIT,
# CI_DEVELOPER_ID_SIGNED_APP_PATH und RELEASE_TAG (z. B. v0.0.0-test, landet als Entwurf).
set -euo pipefail

REPO=matthiasnattke/Kinetic
TEAM=VKR96LH2EF
root="${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/../.." && pwd)}"
: "${GITHUB_TOKEN:?GITHUB_TOKEN fehlt (geheime Umgebungsvariable im Workflow)}"
if [[ -n ${NOTARY_KEYCHAIN_PROFILE:-} ]]; then
  notary=(--keychain-profile "$NOTARY_KEYCHAIN_PROFILE")
else
  : "${NOTARY_APPLE_ID:?NOTARY_APPLE_ID fehlt (geheime Umgebungsvariable im Workflow)}"
  : "${NOTARY_PASSWORD:?NOTARY_PASSWORD fehlt (geheime Umgebungsvariable im Workflow)}"
  notary=(--apple-id "$NOTARY_APPLE_ID" --password "$NOTARY_PASSWORD" --team-id "$TEAM")
fi
: "${CI_COMMIT:?CI_COMMIT fehlt – läuft das hier in Xcode Cloud?}"

# Die von Xcode Cloud mit Developer ID signierte App
src="${CI_DEVELOPER_ID_SIGNED_APP_PATH:-}"
[[ $src == *.app ]] || src=$(find "${src:-/nonexistent}" -maxdepth 2 -name '*.app' -print -quit 2>/dev/null || true)
if [[ -z $src || ! -d $src ]]; then
  echo "Keine mit Developer ID signierte App gefunden. Pfade von Xcode Cloud:" >&2
  env | grep '^CI_.*_PATH=' >&2 || true
  exit 1
fi

work=$(mktemp -d)
app="$work/Kinetic.app"
ditto "$src" "$app"
signature=$(codesign -dvv "$app" 2>&1)
[[ $signature == *"Authority=Developer ID Application"* ]] || {
  echo "$src ist nicht mit Developer ID signiert." >&2; exit 1; }
entitlements=$(codesign -d --entitlements - --xml "$app" 2>/dev/null)
if [[ $entitlements == *app-sandbox* ]]; then
  echo "Die App hat die Sandbox-Entitlements – ci_pre_xcodebuild.sh hat sie nicht getauscht." >&2; exit 1
fi
VERSION=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
BUILD=$(plutil -extract CFBundleVersion raw "$app/Contents/Info.plist")
TAG="${RELEASE_TAG:-v$VERSION}"
echo "▸ Kinetic $VERSION ($BUILD) für GitHub"

echo "▸ DMG packen"
stage="$work/stage" && mkdir "$stage"
ditto "$app" "$stage/Kinetic.app"
ln -s /Applications "$stage/Programme"
DMG="$work/Kinetic.dmg"
# hdiutil meldet in Xcode Cloud (macOS 27.3.1) Erfolg, obwohl das Image unvollständig ist, und notarytool lehnt es dann
# ab. Deshalb jedes Image prüfen; taugt es nicht, packt das neuere „diskutil image“ (Volume dann APFS statt HFS+).
dmg_ok() { [[ -s $DMG && $(tail -c 512 "$DMG" | head -c 4) == koly ]] && hdiutil verify -quiet "$DMG"; }
hdiutil create -volname "Kinetic $VERSION" -srcfolder "$stage" -fs HFS+ -format UDZO -ov "$DMG" || true
if ! dmg_ok; then
  echo "  DMG von hdiutil ist unbrauchbar ($(stat -f %z "$DMG" 2>/dev/null || echo 0) Byte) – neu mit diskutil"
  rm -f "$DMG"
  diskutil image create from --format UDZO --volumeName "Kinetic $VERSION" "$stage" "$DMG"
  dmg_ok || { echo "Auch das DMG von diskutil ist unbrauchbar." >&2; exit 1; }
fi

echo "▸ Bei Apple beglaubigen"
result=$(xcrun notarytool submit "$DMG" "${notary[@]}" --wait --output-format json)
echo "$result"
if [[ $(jq -r .status <<<"$result") != Accepted ]]; then
  xcrun notarytool log "$(jq -r .id <<<"$result")" "${notary[@]}" || true
  exit 1
fi
xcrun stapler staple "$DMG"
xcrun stapler staple "$app"   # das Ticket gilt auch für die App im ZIP
spctl --assess --type execute -v "$app"
ZIP="$work/Kinetic.zip"
ditto -c -k --keepParent "$app" "$ZIP"
shasum -a 256 "$DMG" "$ZIP"

# GitHub-API
api() {  # api <Methode> <Pfad oder URL> [curl-Argumente …]
  local method=$1 url=$2; shift 2
  [[ $url == https://* ]] || url="https://api.github.com/repos/$REPO$url"
  curl -fsS -X "$method" -H "Authorization: Bearer $GITHUB_TOKEN" -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" "$url" "$@"
}

notes=$("$root/Scripts/release-notes.sh" "$VERSION")
# Entwürfe haben noch keinen Tag: deshalb in der Liste nach dem Tag-Namen suchen
release=$(api GET "/releases?per_page=100" | jq --arg t "$TAG" 'first(.[] | select(.tag_name == $t)) // empty')
if [[ -z $release ]]; then
  echo "▸ Release $TAG als Entwurf anlegen"
  release=$(jq -n --arg t "$TAG" --arg c "$CI_COMMIT" --arg n "Kinetic $VERSION" --arg b "$notes" \
    '{tag_name: $t, target_commitish: $c, name: $n, body: $b, draft: true}' | api POST /releases --data @-)
else
  id=$(jq -r .id <<<"$release")
  if [[ $(jq -r .draft <<<"$release") == true ]]; then
    echo "▸ Entwurf $TAG aktualisieren"
    # tag_name immer mitschicken: ohne ihn macht GitHub aus dem Entwurf „untagged-…“
    release=$(jq -n --arg t "$TAG" --arg c "$CI_COMMIT" --arg b "$notes" \
      '{tag_name: $t, target_commitish: $c, body: $b}' \
      | api PATCH "/releases/$id" --data @-)
  else
    echo "▸ Veröffentlichten Release $TAG aktualisieren, Tag auf ${CI_COMMIT:0:7}"
    jq -n --arg s "$CI_COMMIT" '{sha: $s, force: true}' | api PATCH "/git/refs/tags/$TAG" --data @- >/dev/null
    release=$(jq -n --arg b "$notes" '{body: $b}' | api PATCH "/releases/$id" --data @-)
  fi
fi
id=$(jq -r .id <<<"$release")

# Dateien ersetzen: neu unter Zwischennamen hochladen, alte löschen, dann umbenennen (kaum eine Lücke)
upload() {  # upload <Datei> <Name> <Content-Type>
  local file=$1 name=$2 type=$3 new old
  for old in $(jq -r --arg n "neu-$name" '.assets[] | select(.name == $n) | .id' <<<"$release"); do
    api DELETE "/releases/assets/$old" >/dev/null   # Rest eines abgebrochenen Laufs
  done
  new=$(api POST "https://uploads.github.com/repos/$REPO/releases/$id/assets?name=neu-$name" \
    -H "Content-Type: $type" --data-binary @"$file" | jq -r .id)
  for old in $(jq -r --arg n "$name" '.assets[] | select(.name == $n) | .id' <<<"$release"); do
    api DELETE "/releases/assets/$old" >/dev/null
  done
  jq -n --arg n "$name" '{name: $n}' | api PATCH "/releases/assets/$new" --data @- >/dev/null
  echo "  $name hochgeladen"
}
echo "▸ DMG und ZIP hochladen"
upload "$DMG" Kinetic.dmg application/x-apple-diskimage
upload "$ZIP" Kinetic.zip application/zip
echo "Fertig: $(jq -r .html_url <<<"$release")"
