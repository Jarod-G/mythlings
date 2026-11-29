# Working with two Claude agents in parallel

Two dev agents (Claude Code, one on each dev's PC) build the game at the same time, and a third **reviewer agent** (Jarod's Claude chat session, run on demand) reviews and merges their work. They never talk directly: **GitHub is their only communication channel**. Humans define the product, make the big calls and test the game. Dev agents code, test and ask questions in writing; the reviewer reviews every PR, merges it and answers `question:human` on the humans' behalf.

## Who is who

| Agent | Dev | GitHub login | Main domain |
| --- | --- | --- | --- |
| `jarod` | Jarod | `Jarod-G` | `core/` (except `core/net/`, `core/save/`, `core/offline/`), `data/`, core tests |
| `quentin` | Quentin | `QuentinKouz` | `scenes/`, `ui/`, `assets/`, `core/net/`, `core/save/`, `core/offline/`, `tools/sim/`, `server/`, `.github/` |
| `reviewer` | Jarod (Claude chat) | `Jarod-G` | Reviews and merges every PR, answers `question:human`. Writes no feature code. |

A dev agent finds its identity with `gh api user --jq .login`, then looks up the matching row in this table. Jarod's dev agent and the reviewer share the `Jarod-G` login: the reviewer is recognised by the `[agent-reviewer]` prefix of its comments.

Shared folders (`docs/`, `CLAUDE.md`, `project.godot`) only change within a story that explicitly plans it.

## Language

- Code, docs, issues, PRs and comments in English. Agent comments are always in English; humans may write in French.
- Player-facing text in French, only in `data/i18n/strings.csv`: a Godot translation CSV with the header
  `key,fr`. Code and other data files use **keys only** (`tr("ui.result.replay")`), never French text.
  Keys are lowercase and dotted: `<area>.<id>.<field>` (e.g. `ui.result.replay`, `monster.ember_fox.name`).
  Each agent adds the keys of its own screens or content. This file is the one exception to the `.csv.import`
  rule: Godot imports it as a translation (no `importer="keep"`, not in `DataLoader.SCHEMAS`), and it is
  listed in `project.godot` under `internationalization/locale/translations`. The first story that needs a
  player-facing string creates the file and that setting.


## Building blocks on GitHub

- **Issues**: one issue = one user story (`type:story`), one contract (`type:contract`) or one bug (`type:bug`). Each story has testable acceptance criteria and a size (`size:1`, `size:2`, `size:3`, `size:5`, `size:8`).
- **Milestones**: `M1 Prototype`, `M2 Solo MVP`, `M3 Online`, `M4 Closed test`.
- **Ownership labels**: `agent:jarod`, `agent:quentin`, `agent:any`. An `agent:any` story can be taken by the agent with nothing else ready, which balances the load. It may touch the other agent's folders (see Rules).
- **Status labels**: `status:ready`, `status:in-progress`, `status:review`, `status:blocked`.
- **Question labels**: `question:jarod`, `question:quentin`, `question:human`.
- **Epics**: labels `epic:E1` to `epic:E9` (see `docs/EPICS.md`).
- **Dependencies**: a `Blocked by #12, #15` line in the issue body. A story is ready only when all its dependencies are closed.
- **Agent log**: a pinned "Agent log" issue. Each agent posts a summary there at the end of a session.

## Contracts

As soon as one agent's work depends on the other's (combat log format, player state, score API…), a **contract** is written first in `docs/contracts/<name>.md`:

1. The contract owner writes it in a `type:contract` PR.
2. The reviewer approves it before anyone codes against it. The consuming agent may comment on the contract PR; the reviewer waits until that comment is resolved before merging.
3. Then each agent codes its side without waiting for the other (with fake data if needed).
4. A contract only changes through a new contract PR approved by both agents.

## Session cycle (`/next`)

1. **Sync**: `git switch main && git pull`.
2. **Inbox first**:
   - questions addressed to me (`question:<me>`) → answer in a comment, then remove the label;
   - my PRs with red CI, or with a review or comment from the reviewer asking for changes → fix.
3. **WIP limit**: if 3 or more of my PRs are open (not merged yet), I start no new story: I only handle the inbox, then close the session and say so in the Agent log.
4. **Pick** the highest-priority ready story: `agent:<me>` (or `agent:any`) + `status:ready`, all dependencies closed. Priority: milestone, then epic, then issue number. A dependency whose PR is open but not merged is **not** closed: if the story needs that unmerged work, I move it to `status:blocked` (one sentence why) and pick another.
5. **Claim**: assign myself, move to `status:in-progress`, comment the plan in 3 to 6 lines.
6. **Code** on a `feat/<number>-<slug>` branch created from an up-to-date `main` (never from an unmerged PR branch), following `CLAUDE.md`: tests first for the core, green tests, project started through the Godot MCP without errors.
7. **Deliver**: PR with `Closes #<number>`, move to `status:review`, description "what / how to test", plus a "Decisions taken" section listing the small details I decided myself (see Rules).
8. **Repeat** from step 2 until the session limit (4 stories by default), the WIP limit, or until nothing is ready.
9. **Close the session**: a comment in the Agent log (done, in progress, blocked, questions asked).

No review is requested from anyone: the reviewer picks up every open PR on its next pass.

## Review and merge (reviewer agent, `/review`)

1. Reviews every open, non-draft PR with green CI: acceptance criteria, contracts, determinism, data-driven values, domains, no secrets.
2. Approves by default. On Quentin's PRs it uses GitHub reviews; on PRs opened with the `Jarod-G` login it cannot approve its own account's PR, so it posts an `[agent-reviewer]` comment instead.
3. Merges approved PRs (squash, branch deleted), oldest first, dependencies before dependents. A PR that no longer merges cleanly goes back to its author with an `[agent-reviewer] Changes requested` comment asking for a rebase on `main`.
4. Answers `question:human` issues as `Decision (reviewer, on behalf of the humans):` and removes the label. It escalates to the humans, and leaves the label, only for product calls: milestone scope, monetization, changes to the core loop or to the GDD pillars. Humans can override any decision by commenting.

## Rules

- Dev agents never merge and never push to `main`. The reviewer merges the PRs it has reviewed, CI green.
- An agent does not modify the other's domain. If it needs to, it asks a question (`question:<other>`) or proposes a story.
- **Exception for `agent:any` stories**: the agent that takes one may edit the other agent's folders, only the files the story needs. The reviewer checks that part of the PR with extra care. `data/i18n/strings.csv` is shared: each agent adds the keys of its own screens or content.
- **Shared memory**: `docs/ARCHITECTURE.md` (where things live) and `docs/DECISIONS.md` (every decision the GDD does not state). Read them instead of searching GitHub. A PR that adds or moves a class, data file or scene updates `ARCHITECTURE.md`; a PR that takes a decision (including its "Decisions taken") adds one line per decision to `DECISIONS.md`. The reviewer answers update `DECISIONS.md` too.
- A PR stays small (about 400 lines of code, excluding data and assets). Beyond that, split the story.
- If an agent is blocked, it moves the story to `status:blocked`, explains why in one sentence and takes the next one. It never waits.
- Every agent comment starts with `[agent-jarod]`, `[agent-quentin]` or `[agent-reviewer]` and is written in English.
- **Speed mode: who decides what.** When `docs/GDD.md` is silent, the agent decides small design details itself (tie-breaks, exact shapes, default values, wording), writes each one in the PR description under "Decisions taken", and keeps going. Only choices that change the game for the player (new rules, balance targets, economy, progression) go to `question:human`; the agent may implement a proposal meanwhile, in data where possible.
- **Reviews approve by default.** A reviewer requests changes only when the PR breaks a contract, the tests, the determinism rule or `docs/GDD.md`. Anything smaller goes in a non-blocking comment with the approval.
- **WIP limit**: an agent with 3 or more open PRs starts no new story (inbox only). A new branch always starts from `main`, never from an unmerged PR branch.
- **Minimal design**: until the assets epic ships, use placeholders (colored shapes + element icon, free pixel font, Kenney CC0 packs). Never block a story over a graphics question.

## The humans' role (~10 min a day each)

1. Start `/next` sessions on your PC (in the evening, or in the background).
2. Ask the reviewer (Jarod's Claude chat) for a review pass when PRs are waiting.
3. Make the product calls the reviewer escalates, and override any decision you disagree with.
4. Now and then, install the APK built from `main` on a phone and play.
