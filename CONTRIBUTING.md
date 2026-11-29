# Contributing to Mythlings

## Branches

Never push directly to `main`. All work starts from a branch up to date with `main`:

| Prefix    | Use                                    | Example                  |
|-----------|----------------------------------------|--------------------------|
| `feat/…`  | new feature / user story               | `feat/turn-based-combat` |
| `fix/…`   | bug fix                                | `fix/summon-crash`       |
| `chore/…` | tooling, CI, dependencies, cleanup     | `chore/update-gut`       |

One PR per user story.

## Commits

We follow [Conventional Commits](https://www.conventionalcommits.org/), in English:

```
<type>(<optional scope>): <imperative description>
```

Common types: `feat`, `fix`, `chore`, `test`, `docs`, `refactor`, `perf`, `ci`.

Examples:

```
feat(combat): add elemental damage calculation
fix(data): fix the cooldown column type
test(rng): check resuming a sequence from a saved state
```

## Pull requests

1. Run the tests locally, they must be green:
   `godot --headless -s addons/gut/gut_cmdln.gd -gexit`
2. Open a PR to `main` and fill in the template (what, why, how to test, screenshots).
3. **The reviewer agent** reviews every PR and merges it once CI is green (see `docs/AGENTS.md`).
4. Tests must be green on the PR.

## Code rules

- Combat is deterministic: no `randf()` / `randi()` / `shuffle()` / `pick_random()`
  outside `core/rng.gd`. Pass a seeded `Rng`.
- `core/` holds pure simulation only (`RefCounted`, no nodes, no scenes).
- No game logic in `scenes/` or `ui/`: they display core state.
- Every balance value comes from `data/*.csv`.
- Code, docs, issues, PRs and comments in English. Player-facing text in French, stored in data files.
