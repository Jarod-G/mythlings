# Android plugins

## `android_installer/`

Installs a downloaded test build from inside the game (E9-11). CI builds it and copies the AAR to
`addons/mythlings_installer/bin/` (not in git); the export plugin there adds it to exports with the
`test_build` feature only, so a release export has neither the plugin nor its permission.

Local build (JDK 17, `ANDROID_HOME`, Gradle 8.11):

```sh
gradle -p plugins/android_installer assembleRelease
mkdir -p addons/mythlings_installer/bin
cp plugins/android_installer/build/outputs/aar/installer-release.aar addons/mythlings_installer/bin/installer.aar
```

A test export then needs `gradle_build/use_gradle_build=true` and the `test_build` custom feature in
`export_presets.cfg`, and `godot --headless --install-android-build-template --export-debug "Android" …`
(see `.github/workflows/android-debug.yml`).
