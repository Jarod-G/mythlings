---
description: Parallel work session — 2 workers by default, each in its own worktree, on PR fixes and stories that do not touch the same screens.
argument-hint: "[number of workers, 2 by default, 4 at most]"
---

You coordinate; you write no code. Workers: $ARGUMENTS (2 if nothing is given, never more than 4).

Read `CLAUDE.md`, `docs/AGENTS.md` and `docs/ARCHITECTURE.md`. Identity, language and prefixes as in `/next`.

1. **Sync**: `git switch main && git pull`. Uncommitted changes: stop and ask me.
2. **Inbox** as in `/next` step 3, but only list the PRs to fix, do not fix them. Answer the questions yourself. Set `status:ready` where the dependencies are closed.
3. **Room**: WIP limit of 5 open PRs, counting the ones the workers will open. No room: workers only fix PRs.
4. **Lanes**: PRs to fix first, then ready stories in the order of `/next` step 4. A lane is 1 or 2 items.
   - Look up the files of each item in `docs/ARCHITECTURE.md`. Two items on the same screen, the same core class, the save shape (`PlayerState.VERSION`) or a contract go in the **same lane**, one after the other, or wait.
   - `main.gd`, `strings.csv` and `ARCHITECTURE.md` are shared by all: allowed.
   - A story that needs an open PR waits.
   - Fewer than 2 independent lanes: say so, run `/next` instead.
5. **Announce** the lanes in 1 line each, claim the stories (`status:in-progress`), then start one `story-worker` agent per lane, all in the same message. Prompt: the items, the files and classes the lane needs (you already looked them up: name them, so that it does not search again), the files the other lanes own.
6. **Wait** for all of them. Do not do their work. A worker that failed: one new try with what blocked it, then `status:blocked` with one sentence.
7. **Check**: for each PR, right issue closed, CI started, `gh pr view <n> --json mergeable`. Two of the new PRs in conflict with each other: nothing to do now, say which one to merge first.
8. **Clean**: `git worktree list`; remove a worktree only if its branch is pushed and its tree is clean. Never `--force`.
9. **End**: Agent log comment, then the same here in 6 lines at most: delivered, blocked, merge order.

Never: merge, push to `main`, start a second round by yourself.
