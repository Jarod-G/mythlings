# Working with two Claude agents in parallel

Two Claude Code agents work at the same time, one on each dev's PC. They never talk directly: **GitHub is their only communication channel**. Humans define the product, answer questions and merge. Agents code, test, review each other and ask each other questions in writing.

## Who is who

| Agent | Dev | GitHub login | Main domain |
| --- | --- | --- | --- |
| `jarod` | Jarod | `Jarod-G` | `core/` (except `core/net/`, `core/save/`, `core/offline/`), `data/`, core tests |
| `quentin` | Quentin | `QuentinKouz` | `scenes/`, `ui/`, `assets/`, `core/net/`, `core/save/`, `core/offline/`, `tools/sim/`, `server/`, `.github/` |

An agent finds its identity with `gh api user --jq .login`, then looks up the matching row in this table.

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
2. The other agent must approve it before anyone codes against it.
3. Then each agent codes its side without waiting for the other (with fake data if needed).
4. A contract only changes through a new contract PR approved by both agents.

## Session cycle (`/next`)

1. **Sync**: `git switch main && git pull`.
2. **Inbox first**:
   - questions addressed to me (`question:<me>`) → answer in a comment, then remove the label;
   - PRs where my review is requested → review (see `/review`);
   - my PRs with requested changes or red CI → fix.
3. **WIP limit**: if 3 or more of my PRs are open and waiting for review, I start no new story: I only handle the inbox, then close the session and say so in the Agent log.
4. **Pick** the highest-priority ready story: `agent:<me>` (or `agent:any`) + `status:ready`, all dependencies closed. Priority: milestone, then epic, then issue number. A dependency whose PR is open but not merged is **not** closed: if the story needs that unmerged work, I move it to `status:blocked` (one sentence why) and pick another.
5. **Claim**: assign myself, move to `status:in-progress`, comment the plan in 3 to 6 lines.
6. **Code** on a `feat/<number>-<slug>` branch created from an up-to-date `main` (never from an unmerged PR branch), following `CLAUDE.md`: tests first for the core, green tests, project started through the Godot MCP without errors.
7. **Deliver**: PR with `Closes #<number>`, move to `status:review`, request review from the other dev, description "what / how to test", plus a "Decisions taken" section listing the small details I decided myself (see Rules).
8. **Repeat** from step 2 until the session limit (4 stories by default), the WIP limit, or until nothing is ready.
9. **Close the session**: a comment in the Agent log (done, in progress, blocked, questions asked).

## Rules

- An agent never merges and never pushes to `main`. Humans merge approved PRs.
- An agent does not modify the other's domain. If it needs to, it asks a question (`question:<other>`) or proposes a story.
- **Exception for `agent:any` stories**: the agent that takes one may edit the other agent's folders, only the files the story needs. The owner of those folders reviews the PR. `data/i18n/strings.csv` is shared: each agent adds the keys of its own screens or content.
- A PR stays small (about 400 lines of code, excluding data and assets). Beyond that, split the story.
- If an agent is blocked, it moves the story to `status:blocked`, explains why in one sentence and takes the next one. It never waits.
- Every agent comment starts with `[agent-jarod]` or `[agent-quentin]` and is written in English.
- **Speed mode: who decides what.** When `docs/GDD.md` is silent, the agent decides small design details itself (tie-breaks, exact shapes, default values, wording), writes each one in the PR description under "Decisions taken", and keeps going. Only choices that change the game for the player (new rules, balance targets, economy, progression) go to `question:human`; the agent may implement a proposal meanwhile, in data where possible.
- **Reviews approve by default.** A reviewer requests changes only when the PR breaks a contract, the tests, the determinism rule or `docs/GDD.md`. Anything smaller goes in a non-blocking comment with the approval.
- **WIP limit**: an agent with 3 or more PRs waiting for review starts no new story (inbox only). A new branch always starts from `main`, never from an unmerged PR branch.
- **Minimal design**: until the assets epic ships, use placeholders (colored shapes + element icon, free pixel font, Kenney CC0 packs). Never block a story over a graphics question.

## The humans' role (~15 min a day each)

1. Read the Agent log.
2. Answer `question:human` issues.
3. Test on a phone the APK of `status:review` PRs approved by the other agent, then merge.
4. Start a `/next` session (in the evening, or in the background while doing something else).
