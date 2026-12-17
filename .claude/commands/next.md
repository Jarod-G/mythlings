---
description: Autonomous work session — handles the inbox, then picks up and delivers the next ready stories.
argument-hint: "[number of stories, 4 by default]"
---

Read `CLAUDE.md`, `docs/AGENTS.md`, `docs/ARCHITECTURE.md` and the `docs/decisions/` files of the areas you touch, then follow exactly the session cycle described in `docs/AGENTS.md`.

Maximum number of stories to deliver this session: $ARGUMENTS (4 if nothing is given).

Guidelines:

1. **Identity**: `gh api user --jq .login`, then find your agent (`jarod` or `quentin`) and the other dev in `docs/AGENTS.md`. Prefix each of your GitHub comments with `[agent-<you>]` and write them in English.

2. **Sync**: `git switch main && git pull`. If uncommitted local changes remain, stop and ask me what to do with them.

3. **Inbox**, before any new story:
   - `gh issue list --label question:<you>` → answer in a comment, then remove the label;
   - `gh pr list --author @me`, then `gh pr view <n> --comments` on **each** one → fix PRs with red CI, or with a review or a `[reviewer-jarod]` / `[reviewer-quentin]` comment (older: `[agent-reviewer]`) asking for changes that your later commits do not address. Apply every requested change, not only the rebase on `main`;
   - set `status:ready` on stories whose dependencies (`Blocked by #…`) have all just been closed.

   **WIP limit**: then count your open PRs: `gh pr list --author @me --json number --jq length`. Jarod's dev agent and the reviewer share a login, so on Jarod's PC this counts Jarod's PRs only. The limit is 5 because open PRs never depend on each other (each branch starts from `main`); a blocked story never stops the session: take any other ready story it does not touch. If 5 or more of your PRs are still open, start no new story of size 3 or more. **Small-work exception**: at or over the limit, still take ready `size:1` or `size:2` stories and bugs (`type:story` / `type:bug`) whose dependencies are all merged and that need no open PR or branch: branch from `main`, one PR each, bugs first. Nothing small left: say so in the Agent log and go to the end (step 9).

4. **Pick a story**: first any `status:ready` story labelled `priority:high` (human priority, `agent:<you>` or `agent:any`); otherwise `gh issue list --label status:ready --label agent:<you>`, then `agent:any` if there is nothing. Take the highest-priority one (milestone, then epic, then lowest number) whose dependencies are all closed. A dependency with an open, unmerged PR is not closed: if the story needs that work, move it to `status:blocked` with one sentence why, and take the next one. If nothing is ready, say so in the Agent log and go to the end.

5. **Claim**: `gh issue edit <n> --add-assignee @me --add-label status:in-progress --remove-label status:ready`, then a comment with your plan in 3 to 6 lines.

6. **Build** on `feat/<n>-<slug>`, created from an up-to-date `main` (never from an unmerged PR branch):
   - for the core, write the tests that express the acceptance criteria first;
   - stay in your domain. If you need something from the other side, ask with `question:<other>` and work with fake data;
   - when the GDD is silent on a small detail (tie-break, exact shape, default value, wording), decide it yourself and keep going; ask `question:human` only for choices that change the game for the player (new rules, balance targets, economy, progression);
   - green headless tests for the files you touched (full suite = CI), then run the project through the Godot MCP and fix any error;
   - update `docs/ARCHITECTURE.md` if you added or moved a class, data file or scene, and add one line per decision taken to the area file in `docs/decisions/`;
   - tick the acceptance criteria met in the issue.

7. **Deliver**: commit(s) in Conventional Commits (English), push, then
   `gh pr create --fill --body "Closes #<n>…"` with "what / how to test" and a "Decisions taken" section (each small detail you decided, one line each). Request no reviewer: the reviewer agent picks up every open PR. Move the issue to `status:review`.

8. **Loop**: go back to step 3 until the story limit is reached, or the WIP limit is reached and no small independent work is left.

9. **End of session**: a comment in the Agent log (delivered, in progress, blocked, questions asked), then the same summary here in 5 lines max.

Forbidden: merging, pushing to `main`, modifying the other agent's domain, deciding alone a choice that changes the game for the player (→ `question:human`), basing a branch on an unmerged PR branch.
