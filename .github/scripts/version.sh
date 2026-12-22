#!/bin/sh
# The version of the game at HEAD (#755), from what was merged since .github/version_base was last
# written: every merged PR that added a patch note is one step, a `new` note the middle number (the
# last goes back to 0), `improved` or `fixed` the last one. The first number only moves when the base
# file is rewritten (Jarod's call). Needs the full history. Usage: version.sh (at the repo root)
set -eu
BASE_FILE=.github/version_base
if [ "$(git rev-parse --is-shallow-repository)" != "false" ]; then
  echo "version.sh: the full git history is needed (fetch-depth: 0)" >&2
  exit 1
fi
IFS=. read -r MAJOR MINOR PATCH <<BASE
$(tr -d '\r ' < "$BASE_FILE")
BASE
START=$(git log -1 --format=%H -- "$BASE_FILE")
if [ -n "$START" ]; then
  for commit in $(git log --first-parent --reverse --format=%H "$START"..HEAD); do
    notes=$(git diff --no-renames --diff-filter=A --name-only "$commit^" "$commit" \
      -- 'data/patch_notes/*.csv')
    [ -n "$notes" ] || continue
    kinds=$(for note in $notes; do git show "$commit:$note" | tr -d '\r' | tail -n +2 | cut -d, -f3; done)
    if printf '%s\n' "$kinds" | grep -qx new; then
      MINOR=$((MINOR + 1))
      PATCH=0
    else
      PATCH=$((PATCH + 1))
    fi
  done
fi
echo "$MAJOR.$MINOR.$PATCH"
