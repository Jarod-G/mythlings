#!/bin/sh
# The part of a test build a content pack cannot change (E9-30): the Godot version and a hash of
# what only an APK carries or only reads at start (native plugin, export options, project settings).
# The same id means the pack of a newer build runs in the installed APK. Run before the version is
# stamped into export_presets.cfg. Usage: engine_id.sh <godot version>
set -eu
HASH=$({
  find plugins/android_installer/src plugins/android_installer/build.gradle.kts \
    plugins/android_installer/settings.gradle.kts plugins/android_installer/gradle.properties \
    plugins/android_reminders/src plugins/android_reminders/build.gradle.kts \
    plugins/android_reminders/settings.gradle.kts plugins/android_reminders/gradle.properties \
    addons/mythlings_installer addons/mythlings_reminders -type f ! -path '*/bin/*' ! -name '*.uid' ! -name '*.import' \
    | LC_ALL=C sort | xargs cat
  grep -v '^version/' export_presets.cfg
  cat project.godot
} | tr -d '\r' | sha256sum | cut -c1-12)
echo "$1-$HASH"
