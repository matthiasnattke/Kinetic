#!/bin/sh
# Xcode Cloud, nach jedem Archiv: „Was soll getestet werden?“ für TestFlight.
# Xcode Cloud liest Xcode/TestFlight/WhatToTest.<Sprache>.txt (neben ci_scripts) und hängt es an den Build.
# Inhalt: der oberste Abschnitt aus CHANGELOG.md bzw. CHANGELOG.en.md, ohne Markdown, höchstens 4000 Zeichen.
set -e
[ "$CI_XCODEBUILD_ACTION" = "archive" ] || exit 0
repo="${CI_PRIMARY_REPOSITORY_PATH:-$(dirname "$0")/../..}"
out="$repo/Xcode/TestFlight"
mkdir -p "$out"
notes() {  # notes <Changelog> <Kopfzeile>
  {
    echo "$2"
    echo
    # Erster Abschnitt „## …“ bis zum nächsten, Fettschrift und Code-Zeichen weg
    awk '/^## /{n++; if (n==2) exit; next} n==1' "$1" | sed '/./,$!d' | sed -e 's/\*\*//g' -e 's/`//g' -e 's/^- /• /'
    echo
    echo "Feedback: direkt über TestFlight oder an mail@couch-blog.de."
  } | cat -s | head -c 3900
}
notes "$repo/CHANGELOG.md" "Neu in diesem Build ($CI_BRANCH):" > "$out/WhatToTest.de-DE.txt"
notes "$repo/CHANGELOG.en.md" "New in this build ($CI_BRANCH):" > "$out/WhatToTest.en-US.txt"
cat "$out/WhatToTest.de-DE.txt"

# Workflow „GitHub“: beglaubigen und als Download an den GitHub-Release hängen
if [ "$CI_WORKFLOW" = "GitHub" ] && [ "${CI_XCODEBUILD_EXIT_CODE:-0}" = 0 ]; then
  "$(dirname "$0")/github-release.sh"
fi
