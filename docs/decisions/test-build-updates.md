# Test build updates

| Decision | Source |
| --- | --- |
| CI signs with the `ANDROID_DEBUG_KEYSTORE_BASE64` secret (alias `androiddebugkey`, password `android`); without it the key is throwaway and nothing is published. | #190 |
| `version/code` is the APK workflow's run number; CI tags its builds `test_build` and writes `build_info.json`, which the game needs to check at all. | #190 |
| The popup shows only over Home; "Plus tard" holds until a newer build or the next launch; only `https` addresses are opened. | #190 |
| Test builds, PR ones included, reach the Supabase project through the `SUPABASE_URL` and `SUPABASE_ANON_KEY` secrets; CI fails on a secret key or a URL that is not `https`, and builds offline without them. | #202 |
| #755: the version is counted from the patch notes added per merged PR since `.github/version_base` (the commit that writes it is that exact version). Android `version/name` is the version alone; the release keeps `mythlings-debug.apk` for the links and adds a `mythlings-<version>.apk` copy. A local build reads "Version de développement". | #755 |
| #756: "the last 5 days" are the 5 latest dates that have patch notes; the build date and size come from the published APK asset, the version from version.json (its format is unchanged). | #756 |
