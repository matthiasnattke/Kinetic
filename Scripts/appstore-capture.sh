#!/bin/zsh
# Nimmt für den Mac App Store pro Sprache auf:
#   - sechs Bildschirmfotos in voller Auflösung, abwechselnd hell und dunkel (für Scripts/appstore-screenshots.py)
#   - vier kurze Clips der animierten Seiten (für Scripts/appstore-video.py)
# Startet Kinetic dafür mehrfach neu und startet es am Ende normal. Braucht „Bildschirmaufnahme“ für das Terminal.
#   Scripts/appstore-capture.sh [Sprachen …]      z. B. Scripts/appstore-capture.sh de en ja
#   SHOTS=0 nur Clips, CLIPS=0 nur Bilder, ONLY="onboarding-4 clip-2" nur diese
# Ergebnis: build/appstore-capture/<Sprache>/<Name>.png und clip-<n>.mov
set -e
cd "$(dirname "$0")/.."
APP=${APP:-build/Kinetic.app}
OUT=${OUT:-build/appstore-capture}
CLIPS=${CLIPS:-1}
SHOTS=${SHOTS:-1}
only=(${=ONLY:-})
wanted() { (( ! $#only )) || (( ${only[(Ie)$1]} )); }
REC=build/tools/record-window  # filmt nur das Fenster: egal, was davor liegt oder wo der Mauszeiger ist
[[ -x $REC ]] || env -u CPATH -u C_INCLUDE_PATH xcrun swiftc -O -sdk "$(xcrun --show-sdk-path)" Scripts/record-window.swift -o $REC
langs=(${@:-de en})

# Bild: Name, Startoptionen, Erscheinungsbild – muss zu SHOTS in appstore-screenshots.py passen
shots=(
  "onboarding-1|-onboardingPage 0|light"
  "onboarding-5|-onboardingPage 4|dark"
  "onboarding-6|-onboardingPage 5|light"
  "onboarding-4|-onboardingPage 3|dark"
  "onboarding-7|-onboardingPage 6|light"
  "settings-gestures|-openSettings Gesten|dark"
  "onboarding-7-dark|-onboardingPage 6|dark"  # nur für die Fensterecke im Video (Clip 2)
)
# Clips: Nummer, Startoptionen, Erscheinungsbild, Sekunden – muss zu CLIPS in appstore-video.py passen
clips=(
  "1|-onboardingPage 0|light|6"
  "2|-onboardingPage 6|dark|8"
  "3|-onboardingPage 5|light|7"
  "4|-openSettings Gesten|dark|7"
)

window() {  # gibt "id x y w h" des größten Kinetic-Fensters aus
  osascript -l JavaScript -e '
    ObjC.import("CoreGraphics");
    var list = ObjC.deepUnwrap(ObjC.castRefToObject($.CGWindowListCopyWindowInfo(1|16, 0)));
    var best = null, area = 0;
    list.forEach(function (w) {
      if (w.kCGWindowOwnerName !== "Kinetic" || w.kCGWindowLayer !== 0) return;
      var b = w.kCGWindowBounds, a = b.Width * b.Height;
      if (a > area) { area = a; best = [w.kCGWindowNumber, b.X, b.Y, b.Width, b.Height].join(" "); }
    });
    best === null ? "" : best;'
}

launch() {  # launch <Sprache> <Erscheinungsbild> <Startoptionen …>
  local lang=$1 look=$2; shift 2
  pkill -x Kinetic || true; sleep 1
  open -n "$APP" --args -AppleLanguages "($lang)" -AppleLocale "$lang" -appearance $look "$@"
  sleep 4
}

for lang in $langs; do
  mkdir -p "$OUT/$lang"
  for s in $shots; do
    [[ $SHOTS == 1 ]] || break
    IFS='|' read name opts look <<<"$s"
    wanted $name || continue
    launch $lang $look ${(z)opts}
    w=($(window)); [[ -n $w ]] || { echo "Kein Fenster: $lang $name"; continue; }
    screencapture -x -o -l "$w[1]" "$OUT/$lang/$name.png"
    echo "$OUT/$lang/$name.png"
  done
  [[ $CLIPS == 1 ]] || continue
  for c in $clips; do
    IFS='|' read n opts look secs <<<"$c"
    wanted clip-$n || continue
    launch $lang $look ${(z)opts}
    w=($(window)); [[ -n $w ]] || { echo "Kein Fenster: $lang clip $n"; continue; }
    rm -f "$OUT/$lang/clip-$n.mov"
    $REC "$w[1]" "$secs" "$OUT/$lang/clip-$n.mov"
    echo "$OUT/$lang/clip-$n.mov"
  done
done
pkill -x Kinetic || true; sleep 1; open "$APP" || true  # normal neu starten
