# CLAUDE.md — Mythlings

## Pitch

Mythlings is an Android auto-battle monster-collection game: the player collects mythical
creatures, builds a team, and fights play out on their own.
Godot 4.7.2 (GDScript), pixel art, 360x640 portrait screen, Mobile renderer.

Full GDD, in French (the reference for design intent): https://claude.ai/artifact/KfkFfp6wz7uPJqnQtfqGRX

## Reference documents

Read before any story:

- [`docs/GDD.md`](docs/GDD.md): condensed game design for agents (numbers, rules). It is the working spec.
  When it is silent, agents decide small details themselves and note them under "Decisions taken" in
  the PR; choices that change the game for the player go to `question:human` (see `docs/AGENTS.md`).
- [`docs/AGENTS.md`](docs/AGENTS.md): two-agent work protocol (GitHub as the only channel,
  labels, `/next` session cycle, rules).
- [`docs/EPICS.md`](docs/EPICS.md): epics, user stories and points per milestone.
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md): one-screen map of where each class, data file and scene lives.
  Read it before opening files.
- [`docs/DECISIONS.md`](docs/DECISIONS.md): every design decision the GDD does not state. Check it before
  deciding or asking.
- [`docs/contracts/`](docs/contracts/): interface contracts between the two agents' domains.
  An approved contract is frozen; code against it, never around it.

Agent commands (`.claude/commands/`, the only source): `/next` (work session), `/review`
(reviewer agents, Opus: review and merge every open PR, answer `question:human`), `/plan-backlog` (creates the GitHub backlog, once, by Jarod's agent).

## Language

- Code, docs, issues, PRs and comments in English.
- Player-facing text in French, only in `data/i18n/strings.csv`: a Godot translation CSV with the header
  `key,fr`. Code and other data files use **keys only** (`tr("ui.result.replay")`), never French text.
  Keys are lowercase and dotted: `<area>.<id>.<field>` (e.g. `ui.result.replay`, `monster.ember_fox.name`).
  Each agent adds the keys of its own screens or content. This file is the one exception to the `.csv.import`
  rule: Godot imports it as a translation (no `importer="keep"`, not in `DataLoader.SCHEMAS`), and it is
  listed in `project.godot` under `internationalization/locale/translations`. The first story that needs a
  player-facing string creates the file and that setting.
- Keys are grouped in blocks by `<area>.<id>` prefix (`monster.ember_fox.*`, `ui.result.*`…). Add a key inside its block; a new block goes in alphabetical order among the blocks of its area (`ui.result.*` between `ui.placement.*` and `ui.settings.*`), never at the end of the file by default. Existing blocks do not move. On a rebase conflict in this file, keep both sides.


## Writing style (save tokens)

All agents, English, fewest words possible:
- Terminal replies: caveman style. Result + blockers only, fragments OK, no narration, no step recaps.
- PR body: `What` (bullets), `Test` (1 line), `Decisions` (bullets, only if any). Nothing else.
- Issue, review and Agent log comments: 1 to 5 short lines.
- Code comments: only where non-obvious.
Player-facing text stays French in `strings.csv`.

## Session speed (save time and tokens)

- Locally, run only the test files you touch or that cover what you changed (`-gconfig= -gtest=res://tests/...`: without `-gconfig=` the `.gutconfig.json` dirs make GUT run the whole suite). Never the full suite: CI runs it on every PR, and a PR merges only when CI is green. Red CI on your PR = fix it first thing at the next `/next`.
- `--import` only after a clone, a new `class_name` or a new asset; not before each test run.
- Captures only for stories with a visible change, in **one pass at the end**; none for core-only work.
- Do not loop on the same failing step: after 2 tries, open the PR as draft or ask.

## Layout and what each folder may contain

| Folder     | Allowed content |
|------------|-----------------|
| `core/`    | Pure simulation: combat, economy, seeded RNG, data loading. `RefCounted` classes only. **No nodes, no scenes, no `preload` of `.tscn`, no dependency on `scenes/` or `ui/`.** |
| `data/`    | Source-of-truth CSVs: `monsters.csv`, `skills.csv`, `enemies.csv`, `economy.csv`. Player-facing French text in `data/i18n/strings.csv` (see Language). Each CSV has a `.csv.import` with `importer="keep"` (otherwise Godot imports it as a translation). Every column must be declared in `DataLoader.SCHEMAS`. |
| `scenes/`  | Godot scenes and their scripts, display only: they read core state and animate it. |
| `ui/`      | Themes (`ui/themes/`) and reusable UI components (`ui/components/`). |
| `assets/`  | `sprites/`, `audio/`, `fonts/`. No code. |
| `tests/`   | GUT tests (`test_*.gd`, `extends GutTest`), mirroring the tested tree (`tests/core/…`). Test data in `tests/fixtures/`. |
| `server/`  | Reserved for the Supabase backend (empty for now). |
| `docs/`    | Documentation: GDD, agent protocol, epics, contracts (`docs/contracts/`). |
| `.claude/` | Shared Claude Code commands (`.claude/commands/`). |
| `.github/` | PR / issue templates and CI workflows. |
| `addons/`  | Third-party plugins (GUT 9.7.1). Do not modify. |

## Rules

- **Deterministic combat**: no `randf()`, `randi()`, `randi_range()`, `randf_range()`,
  `Array.shuffle()` or `Array.pick_random()` outside `core/rng.gd`. All randomness goes through
  a seeded `Rng` instance (`Rng.new(seed)`, then `int_range`, `next_float`, `chance`,
  `pick`, `pick_weighted_index`, `shuffle`). Same seed + same inputs = same fight.
- **No game logic in `scenes/` or `ui/`**: rules, calculations and state live in `core/`.
- **Every balance value comes from the CSVs** in `data/` (stats, costs, rates, cooldowns…),
  loaded by `DataLoader`. No magic balance numbers in code.
- **Run the touched tests before every commit**; do not commit if one is red. The full suite is CI's job.
- **One PR per user story**, to `main`, reviewed and merged by a reviewer agent (see `docs/AGENTS.md`).
- New core code comes with GUT tests.

## Commands

Tests (headless, from the repo root):

```sh
godot --headless --import                              # after a clone, a new class_name or a new asset
godot --headless -s addons/gut/gut_cmdln.gd -gexit -gconfig= -gtest=res://tests/core/x/test_y.gd   # touched tests only
godot --headless -s addons/gut/gut_cmdln.gd -gexit    # full suite: CI only
```

On Windows, `godot` means `Godot_v4.7.2-stable_win64_console.exe` (on Jarod's machine:
`C:/Users/ginja/Desktop/godot/Godot_v4.7.2-stable_win64_console.exe`).

### Running the project through the godot MCP

The `godot` MCP server ([godot-mcp](https://github.com/Coding-Solo/godot-mcp)) is declared
in `.mcp.json` and reads the executable from the `GODOT_PATH` environment variable.

- `GODOT_PATH` must point to the `_console.exe` executable **with forward slashes** (`C:/…`):
  the server strips backslashes from paths.
- To check that the project starts without errors:
  1. `run_project` with `projectPath` = repo root, **with forward slashes**
     (e.g. `C:/Users/ginja/Documents/mythlings`);
  2. wait a few seconds, then `get_debug_output`: `errors` must be empty;
  3. `stop_project`.
- After changing `.mcp.json` or `GODOT_PATH`, restart Claude Code.

## Team

- **Dev1 — Jarod**: core, gameplay, data.
- **Dev2 — Quentin**: CI, Android, Supabase, scenes and UI.

Agent domains (from [`docs/AGENTS.md`](docs/AGENTS.md), which is authoritative):

| Agent | Dev | GitHub login | Main domain |
| --- | --- | --- | --- |
| `jarod` | Jarod | `Jarod-G` | `core/` (except `core/net/`, `core/save/`, `core/offline/`), `data/`, core tests |
| `quentin` | Quentin | `QuentinKouz` | `scenes/`, `ui/`, `assets/`, `core/net/`, `core/save/`, `core/offline/`, `tools/sim/`, `server/`, `.github/` |

An agent finds its identity with `gh api user --jq .login`. It does not modify the other's
domain. Exception: an `agent:any` story may edit the other agent's folders, only the files it needs, and the
reviewer checks that part of the PR with extra care. Shared folders (`docs/`, `CLAUDE.md`, `project.godot`) only change in a story that
explicitly plans it.

## Commits

- Conventional Commits (`feat:`, `fix:`, `chore:`, `test:`, `docs:`, `refactor:`, `ci:`…), in English.
- Jarod's commits end with the line:
  ```
  Co-authored-by: QuentinKouz <quentinvegeto@gmail.com>
  ```
  It is the only co-author line: do not add a `Co-Authored-By: Claude` line.
