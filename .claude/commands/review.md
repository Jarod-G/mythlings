---
description: Reviewer agent — reviews every open PR, merges the good ones, answers question:human.
argument-hint: "[PR number, otherwise every open non-draft PR]"
---

Read `CLAUDE.md` and `docs/AGENTS.md` (section "Review and merge"). Prefix your comments with `[agent-reviewer]` and write them in English.

PRs to review: $ARGUMENTS. If nothing is given: every open, non-draft PR, oldest first.

For each PR:

1. Read the linked issue (`Closes #…`), its acceptance criteria and the "Decisions taken" section.
2. Read the diff. Check that CI is green.
3. Check:
   - every acceptance criterion is met, and tested when it is core code;
   - the `CLAUDE.md` rules: determinism (no randomness outside `core/rng.gd`), no game logic in scenes, no hard-coded balance value, English for code and comments, French player-facing text only in `data/i18n/strings.csv`;
   - compliance with the contracts in `docs/contracts/`;
   - the PR stays in its author's domain (or is an `agent:any` story) and stays small;
   - no secret or `service_role` key in the diff;
   - `docs/ARCHITECTURE.md` and `docs/DECISIONS.md` are updated when the PR adds code locations or takes decisions (blocking only if missing for a new class or a decision);
   - the decisions taken are small details; anything that changes the game for the player becomes a `question:human`.
4. Conclude:
   - good: approve (`gh pr review <n> --approve`, or an `[agent-reviewer]` comment on a PR opened with your own login) with 1 to 3 lines, small issues as non-blocking notes, then merge with squash and delete the branch;
   - blocking (breaks a contract, the tests, determinism or `docs/GDD.md`, or does not merge cleanly): request changes with a short precise list (file, problem, expected fix). Do not merge.
5. Merge order: contracts and dependencies first. After each merge, re-check that the next PR still merges cleanly.

Then answer open `question:human` issues as `Decision (reviewer, on behalf of the humans):`, add the line to `docs/DECISIONS.md` (small direct PR), and remove the label, except product calls (milestone scope, monetization, core loop or GDD pillars), which you leave labelled and report to the humans.

Never write feature code. Never push to an author's branch.
