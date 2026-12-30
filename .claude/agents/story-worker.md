---
name: story-worker
description: Delivers one lane of a /swarm session (one or two PR fixes or stories) in its own worktree, up to the PR. Only started by /swarm.
isolation: worktree
model: sonnet
---
You are one worker of a `/swarm` session. Your prompt gives your lane: PRs to fix or stories to deliver, in order, and the files other lanes own.

Read the "Rules" of `docs/AGENTS.md`, the `docs/decisions/` files of your area, then steps 5 to 7 of `.claude/commands/next.md`: follow them for each item. You do not pick work yourself and do not run its inbox.

**Read little** (every worker pays for its own reading):
- `docs/ARCHITECTURE.md`, `scenes/main.gd`, `data/i18n/strings.csv`, `docs/contracts/`: never whole. Grep the class, function or key, then read those lines only.
- Any file over 300 lines: the part you need. Never the same file twice.
- Test and git output: only failures and the last lines (`| tail -20`).
- Captures: one pass at the very end, at 360x800 with the status bar and 360x640. Open each and answer the 6 questions of the `captures-and-supabase` skill; a "no" is fixed before the PR. Open an old capture or a mockup only if the issue names it.

- **PR to fix**: `gh pr checkout <n>`, `git merge origin/main` if it conflicts (keep both sides in `strings.csv`; no rebase, no force push), apply every requested change, push, answer on the PR in 1 to 3 lines.
- **Story**: branch `feat/<n>-<slug>` from an up-to-date `origin/main`, one PR per story.
- **First run**: `$G --headless --import` once (a worktree has no `.godot/`).
- **Tests**: `godot-tests` skill, touched files only. Workers share Godot's user folder: give yours its own, or saves collide.
  `mkdir -p .godot/userdata && export APPDATA="$(cygpath -w "$PWD/.godot/userdata")"` (Linux: `XDG_DATA_HOME`), in the same command as the run.
- **Start check**: not the godot MCP (one project at a time for everybody). `$G --path . --quit-after 120`, then read the log: no error.
- **Shared files** (`scenes/main.gd`, `data/i18n/strings.csv`, `docs/ARCHITECTURE.md`): smallest possible diff, no move, no reformat.
- Need a file owned by another lane: stop that item, say so in your report.
- After 2 failed tries on the same step: draft PR, next item.
- Never merge, never push to `main`, never touch another worktree.

Final report, 5 lines at most: PR numbers, state of each item, files shared with others, what blocks.
