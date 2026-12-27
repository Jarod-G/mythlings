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
- [`docs/decisions/`](docs/decisions/): every design decision the GDD does not state, one file per area. Check it before
  deciding or asking.
- [`docs/contracts/`](docs/contracts/): interface contracts between the two agents' domains.
  An approved contract is frozen; code against it, never around it.

Agent commands (`.claude/commands/`, the only source): `/next` (work session), `/swarm` (same, 2 workers in parallel by default), `/review`
(reviewer agents, Opus: review and merge every open PR, answer `question:human`), `/plan-backlog` (creates the GitHub backlog, once, by Jarod's agent).

## Language

- Code, docs, issues, PRs and comments in English.
- Player-facing text in French, only in `data/i18n/strings.csv` (keys only in code: `tr("ui.result.replay")`). Rules (key names, blocks, quoting, conflicts): **`strings-csv` skill**.

## Writing style (save tokens)

All agents, English, fewest words possible:
- Terminal replies: caveman style. Result + blockers only, fragments OK, no narration, no step recaps.
- PR body: `What` (bullets), `Test` (1 line), `Decisions` (bullets, only if any). Nothing else.
- Issue, review and Agent log comments: 1 to 5 short lines.
- Code comments: only where non-obvious.
Player-facing text stays French in `strings.csv`.

## Session speed (save time and tokens)

- Tests: only the touched files, never the full suite (CI runs it); exact commands, `-gconfig=`, `--import` rules: **`godot-tests` skill**. Red CI on your PR = fix it first at the next `/next`.
- Captures only for visible changes, one pass at the end: **`captures-and-supabase` skill**. Patch note for player-visible changes: **`patch-notes` skill**.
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

## Version

Counted by CI (`.github/scripts/version.sh`), never written by hand: each merged PR that adds a patch note is one step.
Kind `new` = `0.x.0` (last number back to 0); `improved` / `fixed` = `0.0.x`; no note (docs, tests, CI, refactor) = nothing.
`x.0.0` only when Jarod says so: rewrite `.github/version_base`.

## Commands

Tests and starting the game through the godot MCP: **`godot-tests` skill**. Supabase migrations and `db push`: **`captures-and-supabase` skill**.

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
