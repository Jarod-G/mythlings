# Test build updates

| Decision | Source |
| --- | --- |
| CI signs with the `ANDROID_DEBUG_KEYSTORE_BASE64` secret (alias `androiddebugkey`, password `android`); without it the key is throwaway and nothing is published. | #190 |
| `version/code` is the APK workflow's run number; CI tags its builds `test_build` and writes `build_info.json`, which the game needs to check at all. | #190 |
| The popup shows only over Home; "Plus tard" holds until a newer build or the next launch; only `https` addresses are opened. | #190 |
| Test builds, PR ones included, reach the Supabase project through the `SUPABASE_URL` and `SUPABASE_ANON_KEY` secrets; CI fails on a secret key or a URL that is not `https`, and builds offline without them. | #202 |