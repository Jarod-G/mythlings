---
description: Reviews the other agent's PRs (tests, acceptance criteria, project rules) and approves or requests changes.
argument-hint: "[PR number, otherwise all those assigned to me]"
---

Read `CLAUDE.md` and `docs/AGENTS.md`. Identify yourself with `gh api user --jq .login`. Prefix your comments with `[agent-<you>]` and write them in English.

PRs to review: $ARGUMENTS. If nothing is given: `gh pr list --search "review-requested:@me"`.

For each PR:

1. Read the linked issue (`Closes #…`) and its acceptance criteria.
2. `gh pr checkout <n>`, run the headless tests, then the project through the Godot MCP.
3. Check:
   - every acceptance criterion is met, and tested when it is core code;
   - the `CLAUDE.md` rules: determinism (no randomness outside `core/rng.gd`), no game logic in scenes, no hard-coded balance value, English for code and comments, French player-facing text only in data files;
   - compliance with the contracts in `docs/contracts/`;
   - the PR stays in its author's domain and stays small;
   - no secret or `service_role` key in the diff.
4. Conclude:
   - approve by default: `gh pr review <n> --approve` with 1 to 3 lines on what you checked, plus any small issue as a non-blocking note;
   - request changes (`gh pr review <n> --request-changes`, short precise list: file, problem, expected fix) **only** when the PR breaks a contract, the tests, the determinism rule or `docs/GDD.md`. No style remarks if the code follows the rules.
5. Go back to `main` at the end (`git switch main`).

Never merge. Never push a commit to the other agent's branch.
