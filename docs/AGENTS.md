# Working with two Claude agents in parallel

Two dev agents (Claude Code, one on each dev's PC) build the game at the same time, and two **reviewer agents** (Opus) review and merge their work in parallel, every PR, the other dev's first. They never talk directly: **GitHub is their only communication channel**. Humans define the product, make the big calls and test the game. Dev agents code, test and ask questions in writing; the reviewers review every PR, merge it and answer `question:human` on the humans' behalf.

## Who is who

| Agent | Dev | GitHub login | Main domain |
| --- | --- | --- | --- |
| `jarod` | Jarod | `Jarod-G` | `core/` (except `core/net/`, `core/save/`, `core/offline/`), `data/`, core tests |
| `quentin` | Quentin | `QuentinKouz` | `scenes/`, `ui/`, `assets/`, `core/net/`, `core/save/`, `core/offline/`, `tools/sim/`, `server/`, `.github/` |
| `reviewer-jarod` | Jarod (Claude chat, Opus) | `Jarod-G` | Reviews and merges **every** open PR, Quentin's first; answers any `question:human`. Writes no feature code. |
| `reviewer-quentin` | Quentin (Claude Code, Opus, separate worktree) | `QuentinKouz` | Reviews and merges **every** open PR, Jarod's first; answers any `question:human`; checks backlog health. Writes no feature code. |

A dev agent finds its identity with `gh api user --jq .login`, then looks up the matching row in this table. Each reviewer shares its login with a dev agent: reviewers are recognised by the `[reviewer-jarod]` / `[reviewer-quentin]` prefix of their comments (older comments use `[agent-reviewer]`). **Parallel rule: both reviewers review and merge every PR, whoever gets there first**, starting with the other team's PRs, so nothing waits for one human. A reviewer skips a PR that the other reviewer commented on after its last commit (it is being handled). GitHub refuses an approval on a PR from one's own login: the reviewer then posts a `[reviewer-<me>] Approved` comment instead of a review, and merges.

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
- Keys are grouped in blocks by `<area>.<id>` prefix (`monster.ember_fox.*`, `ui.result.*`…). Add a key inside its block; a new block goes in alphabetical order among the blocks of its area (`ui.result.*` between `ui.placement.*` and `ui.settings.*`), never at the end of the file by default. Existing blocks do not move. On a rebase conflict in this file, keep both sides.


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
2. A reviewer approves it before anyone codes against it. The consuming agent may comment on the contract PR; the reviewer waits until that comment is resolved before merging.
3. Then each agent codes its side without waiting for the other (with fake data if needed).
4. A contract only changes through a new contract PR approved by both agents. **Exception (human decision):** a purely additive change (new optional keys, new events or values that consumers can ignore, older versions still valid, saves migrate) can be merged by a reviewer alone, who checks the consumer side and says so in the PR; the consuming agent can still object through a new contract PR.

## Session cycle (`/next`)

1. **Sync**: `git switch main && git pull`.
2. **Inbox first**:
   - questions addressed to me (`question:<me>`) → answer in a comment, then remove the label;
   - my PRs with red CI, or with a review or comment from the reviewer asking for changes → fix.
3. **WIP limit**: if 5 or more of my PRs are open (not merged yet), I start no new story of size 3 or more. **Small-work exception**: at or over the limit, still take ready `size:1` or `size:2` stories and bugs (`type:story` / `type:bug`) whose dependencies are all merged and that need no open PR or branch: branch from `main`, one PR each, bugs first. Otherwise I only handle the inbox, then close the session and say so in the Agent log.
4. **Pick** the highest-priority ready story: `agent:<me>` (or `agent:any`) + `status:ready`, all dependencies closed. Priority: milestone, then epic, then issue number. A dependency whose PR is open but not merged is **not** closed: if the story needs that unmerged work, I move it to `status:blocked` (one sentence why) and pick another.
5. **Claim**: assign myself, move to `status:in-progress`, comment the plan in 3 to 6 lines.
6. **Code** on a `feat/<number>-<slug>` branch created from an up-to-date `main` (never from an unmerged PR branch), following `CLAUDE.md`: tests first for the core, touched tests green (full suite in CI), project started through the Godot MCP without errors.
7. **Deliver**: PR with `Closes #<number>`, move to `status:review`, description "what / how to test", plus a "Decisions taken" section listing the small details I decided myself (see Rules).
8. **Repeat** from step 2 until the session limit (4 stories by default), the WIP limit, or until nothing is ready.
9. **Close the session**: a comment in the Agent log (done, in progress, blocked, questions asked).

No review is requested from anyone: whichever reviewer runs next picks up every open PR.

## Parallel session (`/swarm`)

Same rules as `/next`, with 2 workers by default at once (4 at most), each in its own git worktree. The main session only coordinates: it gives each worker one or two items that share no screen, core class, save shape or contract. The WIP limit of 5 open PRs still holds, for all the workers together. Worth it with 3 independent items or more; otherwise `/next`.

## Review and merge (reviewer agents, `/review`)

1. Reviews every open, non-draft PR with green CI, the other team's first, skipping those the other reviewer commented on after their last commit: acceptance criteria, contracts, determinism, data-driven values, domains, no secrets, and a patch note line for any player-visible change (see Rules).
2. Approves by default with a real GitHub review (`gh pr review --approve`).
3. Merges approved PRs (squash, branch deleted), oldest first, dependencies before dependents. A PR that no longer merges cleanly goes back to its author with a `[reviewer-<me>] Changes requested` comment asking for a rebase on `main`.
4. Answers any open `question:human` issue as `Decision (reviewer, on behalf of the humans):`, adds the line to the area file in `docs/decisions/`, and removes the label. It escalates to the humans, and leaves the label, only for product calls: milestone scope, monetization, changes to the core loop or to the GDD pillars. Humans can override any decision by commenting.
5. `reviewer-quentin` also checks backlog health each pass: `status:ready` only on stories whose dependencies are all closed, no story without testable acceptance criteria, `docs/EPICS.md` in sync with the issues. It fixes labels directly and reports the rest in the Agent log.
6. Never waits for CI: a PR whose CI is still running is left for the next pass.

## Rules

- Dev agents never merge and never push to `main`. The reviewer merges the PRs it has reviewed, CI green.
- An agent does not modify the other's domain. If it needs to, it asks a question (`question:<other>`) or proposes a story.
- **Exception for `agent:any` stories**: the agent that takes one may edit the other agent's folders, only the files the story needs. The reviewer checks that part of the PR with extra care. `data/i18n/strings.csv` is shared: each agent adds the keys of its own screens or content.
- **Shared memory**: `docs/ARCHITECTURE.md` (where things live) and `docs/decisions/` (every decision the GDD does not state, one file per area). Read them instead of searching GitHub. A PR that adds or moves a class, data file or scene updates `ARCHITECTURE.md`; a PR that takes a decision (including its "Decisions taken") adds one line per decision to the area file in `decisions/` (new area: new file, listed in the index). The reviewer answers go there too.
- A PR stays small (about 400 lines of code, excluding data and assets). Beyond that, split the story.
- If an agent is blocked, it moves the story to `status:blocked`, explains why in one sentence and takes the next one. It never waits.
- Every agent comment starts with `[agent-jarod]`, `[agent-quentin]`, `[reviewer-jarod]` or `[reviewer-quentin]` and is written in English.
- **Speed mode: who decides what.** When `docs/GDD.md` is silent, the agent decides small design details itself (tie-breaks, exact shapes, default values, wording), writes each one in the PR description under "Decisions taken", and keeps going. Only choices that change the game for the player (new rules, balance targets, economy, progression) go to `question:human`; the agent may implement a proposal meanwhile, in data where possible.
- **Reviews approve by default.** A reviewer requests changes only when the PR breaks a contract, the tests, the determinism rule or `docs/GDD.md`. Anything smaller goes in a non-blocking comment with the approval.
- **Patch notes**: every PR with a player-visible change adds one file `data/patch_notes/<date>_<id>.csv` (`id,date,kind,text_key`; kind new / improved / fixed; today's date) with its `.csv.import` (`importer="keep"`), and its French text under `notes.<id>` in `strings.csv`. Written for players, never technical (rules and examples: `.claude/skills/patch-notes`). A reviewer asks for it (non-blocking) when missing.
- **WIP limit**: an agent with 5 or more open PRs starts no new story of size 3 or more; small independent `size:1`/`size:2` stories and bugs are still allowed (see the session cycle). A new branch always starts from `main`, never from an unmerged PR branch.
- **Minimal design**: until the assets epic ships, use placeholders (colored shapes + element icon, free pixel font, Kenney CC0 packs). Never block a story over a graphics question.

## The humans' role (~10 min a day each)

1. Start `/next` sessions on your PC (in the evening, or in the background).
2. Start a review pass on your reviewer whenever PRs are waiting (`/review`).
3. Make the product calls the reviewer escalates, and override any decision you disagree with.
4. Now and then, install the APK built from `main` on a phone and play.
