# Site

Showcase page served by GitHub Pages (`.github/workflows/pages.yml`, deploys on push to `main` when `site/` changes).
Static files only; `.gdignore` keeps Godot out of this folder. Screenshots and `fight.mp4` are taken from the real game on a mid-game save (clip: 8 s, muted, under 2 MB), sprites are cropped copies of `assets/sprites/`, `img/social.jpg` is the 1200x630 link preview.

## Parts written at deploy time (#756)

`.github/scripts/build_site.py` copies `site/` and fills the marks of `index.html`; nothing it writes is committed.

| Mark | Content | Source |
| --- | --- | --- |
| `<!--news-->` | "Nouveautés": the last 5 days that have patch notes | `data/patch_notes/`, `data/i18n/strings.csv` |
| `<!--build-->` | version, date and size of the test build, or nothing | `version.json` and the APK asset of the `test-latest` release |
| `<!--count-->` | number of Mythlings, regions and events | `data/monsters.csv`, `campaign_levels.csv`, `events.csv` |

Deployed after each published test build, and when `site/` or the script changes.
Preview: `python3 .github/scripts/build_site.py . build/site`. Test: `python3 .github/scripts/test_build_site.py`.
