---
description: Creates the GitHub backlog (labels, milestones, issues) from docs/EPICS.md. Run once, by Jarod's agent.
---

Read `CLAUDE.md`, `docs/AGENTS.md`, `docs/GDD.md` and `docs/EPICS.md`. You will create the whole project backlog on GitHub with `gh`, in the current repository. Everything is written in English.

1. **Checks.** Get your login with `gh api user --jq .login` and make sure it matches the `jarod` agent in `docs/AGENTS.md`. Check that no milestone and no `type:story` issue already exists. If they do, stop and list what exists.

2. **Labels** (consistent colors per family): `type:story`, `type:contract`, `type:bug`, `agent:jarod`, `agent:quentin`, `agent:any`, `status:ready`, `status:in-progress`, `status:review`, `status:blocked`, `question:jarod`, `question:quentin`, `question:human`, `size:1`, `size:2`, `size:3`, `size:5`, `size:8`, `epic:E1` to `epic:E9`.

3. **Milestones**: `M1 Prototype`, `M2 Solo MVP`, `M3 Online`, `M4 Closed test`.

4. **Pinned "Agent log" issue**: explain in 5 lines what it is for (each agent's end-of-session summary), then pin it.

5. **Contract issues, then stories**, in file order, one per row of the `docs/EPICS.md` tables:
   - title: `[<ID>] <title>`;
   - body: user story "As a … I want … so that …", 3 to 6 testable acceptance criteria as checkboxes, written from `docs/GDD.md` (use the exact GDD numbers), an "Out of scope" section if useful, then `Blocked by #…` with the real issue numbers of the dependencies;
   - labels: type, `agent:*`, `size:*`, `epic:*`;
   - matching milestone;
   - `status:ready` only if the story has no open dependency. Otherwise, no status label.
   Keep track of the ID → issue number mapping as you go to fill in dependencies.

6. **Review by the other agent**: create a "Backlog review" issue with the `question:quentin` label. Ask Quentin's agent to review the `agent:quentin` and `agent:any` stories and to report in a comment what is missing, badly split or badly estimated.

7. **End**: post in the Agent log the number of issues created per milestone and per agent (in points), then give me the same summary here, with the list of `status:ready` stories for each agent.

Do not modify any repository file during this command.
