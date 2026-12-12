#!/bin/zsh
# Schiebt einen geprüften Stand eine Stufe weiter: dev → beta → main (nur Vorspulen, keine Merge-Commits).
# Vorher muss Xcode Cloud den Stand auf GitHub grün gemeldet haben – sonst bricht das Skript ab.
#
#   Scripts/promote.sh beta            dev nach beta  (Xcode Cloud baut daraus TestFlight intern)
#   Scripts/promote.sh main            beta nach main (Xcode Cloud baut den Release-Kandidaten)
#   Scripts/promote.sh main --force    ohne grüne Xcode-Cloud-Prüfung (z. B. vor dem ersten Lauf)
set -euo pipefail
cd "$(dirname "$0")/.."

REPO=matthiasnattke/Kinetic
target=${1:-}
force=0
[[ ${2:-} == --force ]] && force=1
case $target in
  beta) source=dev ;;
  main) source=beta ;;
  *) echo "Aufruf: Scripts/promote.sh beta|main [--force]" >&2; exit 2 ;;
esac

[[ -z $(git status --porcelain --untracked-files=no) ]] || { echo "Erst committen: es gibt ungesicherte Änderungen." >&2; exit 1; }
git fetch -q origin
sha=$(git rev-parse "origin/$source")
echo "▸ $source steht auf $(git log -1 --format='%h %s' "$sha" | cut -c1-100)"

if git merge-base --is-ancestor "$sha" "origin/$target"; then
  echo "$target enthält diesen Stand schon."; exit 0
fi
git merge-base --is-ancestor "origin/$target" "$sha" || {
  echo "$target ist von $source abgewichen – nur Vorspulen ist erlaubt. Bitte von Hand zusammenführen." >&2; exit 1; }

# Xcode Cloud meldet jeden Lauf als Check auf dem Commit.
runs=$(gh api "repos/$REPO/commits/$sha/check-runs" \
  --jq '.check_runs[] | select((.app.slug + " " + .app.name) | test("xcode"; "i")) | "\(.status) \(.conclusion // "-") \(.name)"')
if [[ -z $runs ]]; then
  (( force )) || { echo "Für diesen Stand gibt es noch keine Xcode-Cloud-Prüfung (mit --force trotzdem weiter)." >&2; exit 1; }
else
  echo "$runs" | sed 's/^/  /'
  if echo "$runs" | grep -qv '^completed success '; then
    (( force )) || { echo "Xcode Cloud ist noch nicht durch oder nicht grün (mit --force trotzdem weiter)." >&2; exit 1; }
  fi
fi

echo "▸ $target auf $source vorspulen und hochladen"
git push -q origin "${sha}:refs/heads/${target}"
git fetch -q origin
if [[ $(git branch --show-current) == "$target" ]]; then
  git merge -q --ff-only "origin/$target"
else
  git branch -f "$target" "origin/$target"
fi
echo "Fertig: $target = $(git rev-parse --short "origin/$target"). Xcode Cloud baut jetzt."
