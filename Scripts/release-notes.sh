#!/bin/zsh
# Release-Notes für GitHub, zweisprachig: Englisch oben, Deutsch zum Aufklappen.
# Quelle ist der Abschnitt zur Version in CHANGELOG.en.md und CHANGELOG.md.
#   Scripts/release-notes.sh 1.0.1                        → auf die Standardausgabe
#   Scripts/release-notes.sh 1.0.1 | gh release edit v1.0.1 --notes-file -
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION=${1:?Version fehlt, z. B. 1.0.1}

section() {  # Abschnitt „## <Version> …“ ohne Überschrift; ohne Treffer leer
  awk -v v="$VERSION" '
    /^## / { if (found) exit; split($0, w, " "); if (w[2] == v) { found = 1; next } }
    found' "$1" | perl -0pe 's/\A\n+//; s/\n+\z/\n/'
}

en=$(section CHANGELOG.en.md)
de=$(section CHANGELOG.md)
[[ -n $de ]] || { echo "Kein Abschnitt $VERSION in CHANGELOG.md" >&2; exit 1; }

cat <<EOF
**Download:** open \`Kinetic.dmg\` and drag Kinetic into Applications. The app is signed with Developer ID, app and DMG are notarized by Apple (macOS 14 or later, Apple Silicon and Intel). Alternatively \`Kinetic.zip\`.

${en:-$de}

<details>
<summary>Deutsch</summary>

**Download:** \`Kinetic.dmg\` öffnen und Kinetic in „Programme“ ziehen. Die App ist mit Developer ID signiert, App und DMG sind von Apple notarisiert (macOS 14 oder neuer, Apple Silicon und Intel). Alternativ \`Kinetic.zip\`.

$de

</details>

---

Kinetic is free. If it helps you: ☕ [Buy me a coffee](https://buymeacoffee.com/couch)
EOF
