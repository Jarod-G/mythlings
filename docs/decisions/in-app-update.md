# In-app update

| Decision | Source |
| --- | --- |
| The install plugin is built by CI (`plugins/android_installer/`) and added by `addons/mythlings_installer/` (our own addon) to exports with the `test_build` feature only; only those use the Gradle build. | #285 |
| The APK goes to the cache `updates/` folder; "Annuler" or Android back stops the download and does not ask again this session; 30 s without data is a failure. | #285 |
| Without the plugin or when it fails, the release address opens in the browser as before. | #285 |