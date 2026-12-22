#!/bin/sh
# Tests of version.sh and of the engine id staying free of the version (#755).
set -eu
SCRIPTS=$(cd "$(dirname "$0")" && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cd "$TMP"

git init -q
git config user.name test
git config user.email test@example.test
git config commit.gpgsign false
git config core.autocrlf false
mkdir -p .github data/patch_notes docs

commit() {
  git add -A
  git commit -qm "$1"
}
note() { # <id> <kind>
  printf 'id,date,kind,text_key\n%s,2026-01-01,%s,notes.%s\n' "$1" "$2" "$1" > "data/patch_notes/$1.csv"
}
expect() {
  got=$(sh "$SCRIPTS/version.sh")
  [ "$got" = "$1" ] || { echo "expected $1, got $got" >&2; exit 1; }
}

note old new
commit "before the rule"
echo 0.2.0 > .github/version_base
note rule improved
commit "the rule"
expect 0.2.0
note a fixed
commit fix
expect 0.2.1
note b improved
commit "small addition"
expect 0.2.2
echo text > docs/a.md
commit docs
expect 0.2.2
note c new
commit feature
expect 0.3.0
note d fixed
note e new
commit "one PR, two notes"
expect 0.4.0
note d improved
commit "a note reworded"
expect 0.4.0
for i in 1 2 3 4 5 6 7 8 9 10 11; do
  note "f$i" fixed
  commit "fix $i"
done
expect 0.4.11
echo 1.0.0 > .github/version_base
commit "big change"
expect 1.0.0

# The engine id ignores the stamped version: a new version stays a content pack.
mkdir -p plugins/android_installer/src addons/mythlings_installer
mkdir -p plugins/android_reminders/src addons/mythlings_reminders
touch plugins/android_reminders/build.gradle.kts plugins/android_reminders/settings.gradle.kts \
  plugins/android_reminders/gradle.properties
for file in plugins/android_installer/build.gradle.kts plugins/android_installer/settings.gradle.kts \
  plugins/android_installer/gradle.properties plugins/android_installer/src/a.java \
  addons/mythlings_installer/a.gd project.godot; do
  echo "$file" > "$file"
done
printf 'version/code=1\nversion/name="0.1.0"\n' > export_presets.cfg
before=$(sh "$SCRIPTS/engine_id.sh" 4.7.2)
printf 'version/code=1036\nversion/name="0.2.0"\n' > export_presets.cfg
[ "$(sh "$SCRIPTS/engine_id.sh" 4.7.2)" = "$before" ] || { echo "engine id moved" >&2; exit 1; }
echo "test_version.sh: ok"
