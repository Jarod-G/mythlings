---
description: Reviewer agent (Opus) — reviews and merges every open PR (the other team's first), answers question:human, checks the backlog.
argument-hint: "[PR number, otherwise every open non-draft PR]"
---

Read `CLAUDE.md`, `docs/AGENTS.md` (section "Review and merge"), `docs/ARCHITECTURE.md` and the `docs/decisions/` files of the areas under review. Find your login with `gh api user --jq .login`: you are `reviewer-jarod` (Jarod-G) or `reviewer-quentin` (QuentinKouz). Prefix your comments with `[reviewer-<you>]` and write them in English.

PRs to review: $ARGUMENTS. If nothing is given: every open, non-draft PR, the other team's first, then yours, oldest first within each. Skip a PR the other reviewer commented on after its last commit. Skip a PR whose CI is still running: never wait for CI, it goes to the next pass.

For each PR:

1. Read the linked issue (`Closes #…`), its acceptance criteria and the "Decisions taken" section.
2. Read the diff. Check that CI is green. When you work in a local clone, check the PR out in your reviewer worktree and run the headless tests too.
3. Check:
   - every acceptance criterion is met, and tested when it is core code;
   - the `CLAUDE.md` rules: determinism (no randomness outside `core/rng.gd`), no game logic in scenes, no hard-coded balance value, English for code and comments, French player-facing text only in `data/i18n/strings.csv`;
   - compliance with the contracts in `docs/contracts/`;
   - the PR stays in its author's domain (or is an `agent:any` story) and stays small;
   - no secret or `service_role` key in the diff;
   - `docs/ARCHITECTURE.md` and `docs/decisions/` are updated when the PR adds code locations or takes decisions (blocking only if missing for a new class or a decision);
   - the decisions taken are small details; anything that changes the game for the player becomes a `question:human`.
4. Conclude:
   - good: approve (`gh pr review <n> --approve`; on a PR from your own login GitHub refuses it, so post a `[reviewer-<you>] Approved` comment instead) with 1 to 3 lines, small issues as non-blocking notes, then merge with squash and delete the branch;
   - blocking (breaks a contract, the tests, determinism or `docs/GDD.md`, or does not merge cleanly): request changes with a short precise list (file, problem, expected fix). Do not merge.
5. Merge order: contracts and dependencies first. After each merge, re-check that the next PR still merges cleanly.

Then answer the open `question:human` issues (any author) as `Decision (reviewer, on behalf of the humans):`, add the line to the area file in `docs/decisions/` (small direct PR), and remove the label, except product calls (milestone scope, monetization, core loop or GDD pillars), which you leave labelled and report to the humans.

If you are `reviewer-quentin`, finish with the backlog check of `docs/AGENTS.md` (Review and merge, step 5).

End with a short summary in the Agent log (merged, changes requested, decisions, waiting for CI).

Never write feature code. Never push to an author's branch.
