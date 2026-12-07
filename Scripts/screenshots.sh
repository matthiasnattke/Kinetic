#!/bin/zsh
# Nimmt die Bilder für README und Projektseite auf: alle Seiten der Einführung und alle
# Einstellungsreiter, je Sprache hell und dunkel (<Name>.webp und <Name>-dark.webp). Startet Kinetic dafür mehrfach neu (Startoptionen
# -onboardingPage N, -openSettings <Reiter> und -appearance light|dark) und startet es am Ende normal.
# Braucht die Erlaubnis „Bildschirmaufnahme“ für das Terminal.
#   Scripts/screenshots.sh [Sprachen …]     z. B. Scripts/screenshots.sh de en
# PNG_DIR=<Ordner> behält zusätzlich die Aufnahmen in voller Auflösung (für Scripts/appstore-screenshots.py).
set -e
cd "$(dirname "$0")/.."
APP=${APP:-build/Kinetic.app}
OUT=docs/screenshots
langs=(${@:-de en})
tmp=$(mktemp -d)

window_id() {
  osascript -l JavaScript -e '
    ObjC.import("CoreGraphics");
    var list = ObjC.deepUnwrap(ObjC.castRefToObject($.CGWindowListCopyWindowInfo(1|16, 0)));
    var best = null, area = 0;
    list.forEach(function (w) {
      if (w.kCGWindowOwnerName !== "Kinetic" || w.kCGWindowLayer !== 0) return;
      var a = w.kCGWindowBounds.Width * w.kCGWindowBounds.Height;
      if (a > area) { area = a; best = w.kCGWindowNumber; }
    });
    best === null ? "" : String(best);'
}

shoot() {  # shoot <Sprache> <Name> <Startoptionen …>, hell und dunkel
  local lang=$1 name=$2; shift 2
  shoot_one $lang $name "$@" -appearance light
  shoot_one $lang $name-dark "$@" -appearance dark
}

shoot_one() {
  local lang=$1 name=$2; shift 2
  pkill -x Kinetic || true; sleep 1
  open -n "$APP" --args -AppleLanguages "($lang)" -AppleLocale "$lang" "$@"
  sleep 4
  local id=$(window_id)
  [[ -n $id ]] || { echo "Kein Fenster für $name"; return 1; }
  screencapture -x -o -l "$id" "$tmp/$name.png"
  mkdir -p "$OUT/$lang"
  cwebp -quiet -q 84 -resize 1600 0 "$tmp/$name.png" -o "$OUT/$lang/$name.webp"
  if [[ -n ${PNG_DIR:-} ]]; then mkdir -p "$PNG_DIR/$lang"; cp "$tmp/$name.png" "$PNG_DIR/$lang/"; fi
  echo "$OUT/$lang/$name.webp"
}

for lang in $langs; do
  for p in {0..7}; do shoot $lang onboarding-$((p + 1)) -onboardingPage $p; done
  shoot $lang settings-gestures -openSettings Gesten
  shoot $lang settings-pen-hand -openSettings "Stift & Hand"
  shoot $lang settings-calibration -openSettings Kalibrierung
  shoot $lang settings-spacemouse -openSettings SpaceMouse
done
pkill -x Kinetic || true; sleep 1; open "$APP"
rm -rf "$tmp"
