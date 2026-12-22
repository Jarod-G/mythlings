# Mythlings

Collect mythical creatures, build your team and watch it fight on its own.
An Android pixel-art auto-battle game, playable one-handed in portrait.
Level up your Mythlings, unlock their skills and climb floor after floor.

Game Design Document (French): https://claude.ai/artifact/KfkFfp6wz7uPJqnQtfqGRX

## Requirements

- [Godot 4.7.2](https://godotengine.org/download/archive/) (standard build, not .NET)
- Git
- For the commands below, the Godot executable available as `godot`.
  On Windows, use the `_console.exe` build (it prints output to the terminal),
  for example through an alias:
  ```powershell
  Set-Alias godot "C:/path/to/Godot_v4.7.2-stable_win64_console.exe"
  ```

The [GUT](https://github.com/bitwes/Gut) 9.7.1 test framework is bundled in `addons/gut`.

## Run the game

```sh
godot --path .          # runs the game
godot -e --path .       # opens the editor
```

Or open `project.godot` from the Godot project manager, then press F5.

## Run the tests

```sh
godot --headless --import                              # once, after a clone
godot --headless -s addons/gut/gut_cmdln.gd -gexit
```

Configuration lives in `.gutconfig.json` (every `test_*.gd` under `tests/`).
The exit code is 0 when all tests pass.

On Windows, if the `godot` alias is not defined, call the console executable directly:

```powershell
& "C:/path/to/Godot_v4.7.2-stable_win64_console.exe" --headless -s addons/gut/gut_cmdln.gd -gexit
```

## Continuous integration

Two GitHub Actions workflows run in the
[`barichello/godot-ci:4.7.2`](https://hub.docker.com/r/barichello/godot-ci) container (same version as the editor):

| Workflow | When | What it does |
|----------|------|--------------|
| `Tests` (`.github/workflows/tests.yml`), job `GUT tests (headless)` | every PR and every push to `main` | runs the GUT tests headless; fails if a test fails |
| `Android APK (debug)` (`.github/workflows/android-debug.yml`), job `Build debug APK` | every PR and every push to `main` | builds an arm64-v8a debug APK and attaches it as an artifact; from `main`, publishes it as the test release |

No key is stored in the repo: builds are signed with the keystore of the repo secret
`ANDROID_DEBUG_KEYSTORE_BASE64`.

### Test builds and updates

Every push to `main` publishes the APK to the
[`test-latest` pre-release](https://github.com/Jarod-G/mythlings/releases/tag/test-latest) with a
`version.json` and a content pack (`mythlings.pck`). An installed test build must be the latest to
be played (offline: 24 h after its last check): on launch and resume it downloads the pack and
restarts, or the APK when the engine changed. Release exports never check.

**One-time setup (repo admin).** Create the keystore, store it as a secret, keep a private copy
(losing it means testers must uninstall once):

```sh
keytool -genkeypair -keystore debug.keystore -alias androiddebugkey -keyalg RSA -keysize 2048 \
  -validity 10000 -storepass android -keypass android -dname "CN=Android Debug,O=Android,C=US"
base64 -w0 debug.keystore | gh secret set ANDROID_DEBUG_KEYSTORE_BASE64
```

The alias and passwords must stay these. Until the secret exists, each build has a throwaway key and
nothing is published.

Then the two secrets that let test builds reach Supabase (project settings, *API keys*):

```sh
gh secret set SUPABASE_URL        # https://<ref>.supabase.co
gh secret set SUPABASE_ANON_KEY   # publishable (sb_publishable_…) or anon key
```

Never the `service_role` / `sb_secret_` key: it can be read from the APK, and the build refuses it.
Without these secrets (forks) the build stays offline.

## Testing a PR on an Android phone

### Get the APK

- **From GitHub**: on the PR, *Checks* tab → *Android APK (debug)* workflow → at the bottom of the
  page, *Artifacts* section, download `mythlings-debug-pr<number>` (a `.zip` containing
  `mythlings-debug.apk`). Artifacts are kept for 14 days.
- **From the command line**:
  ```sh
  gh run list --workflow android-debug.yml --branch <pr-branch>   # find the run id
  gh run download <run-id> --name mythlings-debug-pr<number> --dir apk
  ```

### Install the APK

- **With a cable (adb)**: enable *Developer options* then *USB debugging* on the phone, plug it in and
  accept the computer's fingerprint, then:
  ```sh
  adb install -r apk/mythlings-debug.apk
  ```
  `adb` comes with the Android SDK (`platform-tools`).
- **Without a cable**: send the APK to the phone (Drive, email…), open it and allow installing unknown
  apps for the app you used when Android asks.

If Android refuses the update ("app not installed", incompatible signatures), the previous build
was signed with another key (before the secret existed, or on your machine): uninstall it first.
Android also refuses a build with a lower version code, such as an older PR build.

To export yourself from the editor: *Editor → Editor Settings → Export → Android*, set the JDK 17 and
Android SDK paths, then *Project → Export… → Android*.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).
