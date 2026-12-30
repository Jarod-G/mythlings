---
name: captures-and-supabase
description: Captures for human validation of visible changes, and Supabase migrations / db push. Use when a story changes what the player sees, or adds a file to server/supabase/migrations.
---
# Captures (visible changes only)

- One pass at the end of the story, never during development; none for core-only work.
- PNG at **360x800 with the 30 px status bar** (the players' phones) in `docs/ui/<story-slug>/<state>.png`, one per meaningful state (empty, filled, error, before/after), plus one at 360x640. Long flows: 3–6 captures, not a frame per step.
- Tool: `godot --path . --resolution 360x800 -s res://tools/captures/readability_pass.gd -- <out dir> <calls>` (`calls`: methods of `main`, e.g. `show_tab:shop`). It prints texts on each other, texts cut by a panel, small buttons: fix each line, or say in the PR why it is wanted.
- Use a full save (many monsters, long names, large numbers), not a new one.
- **Open every PNG and answer the 6 questions. One "no" = fix, then capture again:**
  1. Is anything over, under or through something else (popup, title, picture, status bar, bottom nav)?
  2. Is every text whole, with no lone "%" or word on its own line, and no raw key (`ui.…`)?
  3. Are the pictures there (no white square, no empty frame) and sharp?
  4. Is there no large empty area, and nothing pushed off the bottom?
  5. Is it clear in two seconds what to tap?
  6. Does it match the mockup of the issue, side by side?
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
