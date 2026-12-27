---
name: captures-and-supabase
description: Captures for human validation of visible changes, and Supabase migrations / db push. Use when a story changes what the player sees, or adds a file to server/supabase/migrations.
---
# Captures (visible changes only)

- One pass at the end of the story, never during development; none for core-only work.
- PNG at 360x640 in `docs/ui/<story-slug>/<state>.png`, one per meaningful state (empty, filled, error, before/after). Long flows: 3–6 captures, not a frame per step.
- List them in the PR body under `Test`. The human validates them; the reviewer merges after "ok".
- Never generate collectable monster sprites; UI art (icons, effects, props) is allowed, shown in a capture.

# Supabase

- Migrations: new file `server/supabase/migrations/<YYYYMMDDHHMMSS>_<slug>.sql`, never edit a pushed one. Add/adjust its `tests_*.sql`.
- **CI does not apply migrations.** After merge a project admin runs, from `server/`, **on an up-to-date `main`** (`git switch main && git pull` first, check `git branch --show-current`):
  `npx -y supabase@3.4.0 db push --remote` (and `functions deploy` for a changed function). Running it on another branch silently skips new files. Always `--remote`, and check first that the linked project is "Mythlings Project" (`supabase projects list`).
- A file still not applied after a day opens the issue "db push needed" (`db-push-check.yml`).
- The PR says "needs db push" and the game keeps working before the push (unknown values dropped quietly, never misread as another error).
- Never commit `config/env.cfg`; the service_role/secret key lives only in GitHub secrets.
- Details: `server/README.md`.
