# C2 — Monster data and asset naming

| | |
| --- | --- |
| Owner | `jarod` (data) |
| Consumers | `quentin` (placeholders E2-3, placement E2-2, Grimoire E7-3, monster screen E7-4, sprite pipeline E8-2, sprites E8-4) |
| Version | 3 (v1: #66; v2 moves player-facing text to `data/i18n/strings.csv`; v3 adds `data/friendship.csv`, §8) |
| Status | Draft — frozen once approved by Quentin's agent (see `docs/AGENTS.md`) |

This contract fixes the columns of `data/monsters.csv` and `data/skills.csv`, the display columns of
`data/enemies.csv`, the closed value sets they use, the identifier rules, and how monster sprites and element
icons are named.

The CSVs currently in `data/` are placeholders from the project setup. E1-1 (#7) migrates them and
`DataLoader.SCHEMAS` to this contract; E3-1 (#13) fills them.

## 1. Identifiers

- Every `id` (monster, skill, closed-set value) is ASCII `snake_case`: `^[a-z][a-z0-9_]*$`, unique in its
  table.
- **Monster and enemy ids share one namespace**: an id is unique across `monsters.csv` and `enemies.csv`. The
  `monster_id` of a contract C1 `spawn` event is therefore enough to find the row, whichever file it is in.
- **An id is never renamed once published** (merged to `main`): saves, scores, sprites and replays point to it.
  A removed monster keeps its id reserved.
- Ids are in English. Code never shows an id to the player.
- **No French text in these CSVs.** Player-facing text lives in `data/i18n/strings.csv` (`CLAUDE.md`,
  Language), under keys derived from the ids (§2.1). The display calls `tr(key)`.

## 2. Closed value sets

Columns that take a closed value use the ids below. The French names are those of the GDD glossary.

| Set | Id → French name |
| --- | --- |
| Element (8) | `flame` Flamme · `tide` Marée · `sylve` Sylve · `rock` Roche · `storm` Orage · `frost` Givre · `light` Lumière · `mist` Brume |
| Rarity (4) | `common` Commun · `rare` Rare · `epic` Épique · `legendary` Légendaire |
| Lineage (6) | `totem_beast` Bêtes Totems · `colossus` Colosses · `wandering_spirit` Esprits Errants · `sylph` Sylphes · `drac` Dracs · `hollow` Creux |
| Role (6) | `guardian` Gardien · `blade` Lame · `arcanist` Arcaniste · `support` Soutien · `binder` Entraveur · `stalker` Traqueur |
| Skill kind (2) | `passive` · `ultimate` |
| Skill shape (7) | `single` · `line` · `column` · `cross` · `adjacent` · `all` · `self` |
| Skill side (2) | `enemy` · `ally` |

Adding a value to a set is a contract change (new contract PR).

### 2.1 Text keys

Every player-facing text of this contract is a key of `data/i18n/strings.csv`, built from an id:

| Key | Text | Required |
| --- | --- | --- |
| `monster.<id>.name` | display name of a monster or an enemy (shared id namespace, §1) | yes |
| `monster.<id>.description` | short text for the monster sheet (E3-3) | no |
| `monster.<id>.lore` | Grimoire entry (E3-3) | no |
| `skill.<id>.name` | skill name | yes |
| `skill.<id>.description` | skill text shown to the player | yes |
| `element.<id>.name`, `rarity.<id>.name`, `lineage.<id>.name`, `role.<id>.name` | names of the closed values above (French names of the table) | yes |

A required key is added in the same PR as the row that needs it; the core tests check that every required
key exists. When an optional key is missing, the display shows nothing (it never shows the key).

## 3. `data/monsters.csv`

One row per monster.

| Column | Type | Required | Allowed values / meaning |
| --- | --- | --- | --- |
| `id` | string | yes | Identifier (§1). |
| `element` | string | yes | Element id (§2). |
| `rarity` | string | yes | Rarity id (§2). Only changes how hard the monster is to obtain. |
| `lineage` | string | yes | Lineage id (§2). |
| `role` | string | yes | Role id (§2). |
| `hp` | int | yes | Reference HP, > 0. |
| `atk` | int | yes | Reference attack, ≥ 0. |
| `def` | int | yes | Reference defence, ≥ 0. |
| `spd` | int | yes | Reference speed, > 0. |
| `passive_id` | string | yes | Id of a `skills.csv` row with `kind` = `passive`. |
| `ultimate_id` | string | yes | Id of a `skills.csv` row with `kind` = `ultimate`. |

`hp`, `atk`, `def` and `spd` are the values the power budget is computed on
(`HP/10 + ATK + 1.5 × DEF + 2 × SPD`, `docs/GDD.md` §7). How they scale with level, awakening and relics is
a core rule (E4-2, E4-4), not part of this contract: the UI reads the computed stats from the core, never
recomputes them from the CSV.

Hidden links (pairs of monsters from the same myth, E3-5 #63) live in their own core-internal CSV defined by
that story, not in `monsters.csv`.

## 4. `data/enemies.csv`

One row per enemy that is not a collectable monster (for example bosses). An opponent that is also a
collectable monster uses its `monsters.csv` row. Only the columns the display reads are
part of this contract; stats, phases and other combat columns are core-internal and added by the stories that
need them (E5, E6).

| Column | Type | Required | Allowed values / meaning |
| --- | --- | --- | --- |
| `id` | string | yes | Identifier (§1), unique across `monsters.csv` and `enemies.csv`. |
| `element` | string | yes | Element id (§2). |
| `lineage` | string | yes | Lineage id (§2). |
| `role` | string | yes | Role id (§2). |

## 5. `data/skills.csv`

One row per skill (a passive or an ultimate). This file holds what the UI shows; the effect parameters
(damage ratio, heal, shield, stun duration…) live in a core-internal file, `data/skill_effects.csv`, defined
by E1-6 (#12). The UI never reads that file.

| Column | Type | Required | Allowed values / meaning |
| --- | --- | --- | --- |
| `id` | string | yes | Identifier (§1). Convention: `<monster_id>_passive`, `<monster_id>_ultimate`. |
| `kind` | string | yes | `passive` or `ultimate`. |
| `side` | string | yes | `enemy` or `ally`: which side the skill affects. A self-only skill uses `ally` + `self`. |
| `shape` | string | yes | Shape id (§2). The area to highlight; for a passive, the area of its effect. |

## 6. Data rules

- Every column of a CSV is declared in `DataLoader.SCHEMAS` with its type; an unknown or missing column is a
  load error (`DataLoader.errors`).
- Every CSV has a `.csv.import` with `importer="keep"`.
- Encoding UTF-8, comma separator, header on the first line, text containing a comma in double quotes.
- An empty optional value is an empty string (never `null` or `-`).

## 7. Assets

### Monster sprites

```
assets/sprites/monster_<id>_<anim>.png
```

- `<id>`: the `id` in `monsters.csv` or `enemies.csv`. Enemies use the same pattern and the same
  animation list.
- `<anim>`, closed list:

| `<anim>` | When | Loops |
| --- | --- | --- |
| `idle` | standing | yes |
| `attack` | basic attack (`action` event of C1) | no |
| `cast` | ultimate (`ultimate` event of C1) | no |
| `hit` | damage taken (`damage` event of C1) | no |
| `ko` | death (`death` event of C1) | no, holds the last frame |

- One PNG per animation: a **horizontal strip of 48 × 48 px frames**, no spacing, no margin. Frame count =
  image width / 48.
- Transparent background, imported with the Nearest filter (`docs/GDD.md` §9).
- Frame rate and orientation are set by the sprite pipeline (E8-2) and the style guide (E8-1).
- Until sprites exist (E8-4), the display uses placeholders (E2-3); a missing file is not an error.

Example: `assets/sprites/monster_ember_fox_idle.png` (192 × 48, 4 frames).

### Element icons

```
assets/sprites/icon_element_<element>.png
```

- `<element>`: an element id (§2). 16 × 16 px, one frame, transparent background.
- 8 files, one per element. Example: `assets/sprites/icon_element_frost.png`.

## 8. `data/friendship.csv` (#859)

| Column | Type | Meaning |
| --- | --- | --- |
| `id` | string | `fight_won`, `fight_lost`, `petting`, `daily_fight_cap`, `heart_1` to `heart_5`. All required. |
| `value` | int > 0 | Points given, the cap, or the total points a heart needs (rising from `heart_1` to `heart_5`). |
| `opens` | string | On the `heart_<n>` rows only, empty elsewhere: what the heart opens. `page` (the story page, `monster.<id>.page`), `pose` (the camp pose) or a `camp_*` id the display knows; an unknown id shows nothing. |

First values:

```
id,value,opens
fight_won,10,
fight_lost,3,
petting,10,
daily_fight_cap,100,
heart_1,50,camp_fire
heart_2,250,camp_wave
heart_3,700,page
heart_4,1600,camp_near
heart_5,3000,pose
```

## 9. `data/dialogues.csv`: scene steps (#878)

A scene is every row with the same `level_id` and `moment` (the moments of today), in file order. Its
**scene id** is `<level_id>_<moment>`. Columns: `id`, `level_id`, `moment`, `speaker`, then three new
ones, all empty on the rows written before this section, which keep their meaning (a plain line):

| Column | Content |
|---|---|
| `kind` | `line` (or empty), `stage` (a direction, no text) or `choice` (a button of the player). |
| `action`, `value` | Only on `stage` rows: one action of the table below and its value. |
| `answer` | `1` or `2` on the rows that answer the first or second button of the choice above; empty otherwise. |

- `speaker` is an actor: `storyteller`, `unknown` (plate "???"), or a monster or enemy id. On a `stage`
  row it names who acts; it is empty for actions on the scene itself.
- A `line` and a `choice` show `dialogue.<id>.text`: two lines at most at 17 px.
- `choice` rows are consecutive: one (a single button, the player's line, nothing saved) or two. A scene
  has at most one two-button choice. After the answer rows the scene goes on with the rows without
  `answer`. A choice never gives or costs anything.

| `action` | Actor | `value` |
|---|---|---|
| `backdrop` | no | `ground_<region>` (`_dark` for its night), `camp`, `camp_low`, `camp_out`, `picture:<sprite name>`, `black` |
| `enter` | yes | `<spot>:<gait>`, spot `left` / `center` / `right`, gait `jump` / `steps` / `slow` / `fast` |
| `move` | yes | `<spot>:<gait>` |
| `leave` | yes | a gait |
| `turn`, `bow`, `lean`, `shake`, `close_up` | yes | empty |
| `grow`, `shrink` | yes | final scale, a whole number from 1 to 8 (actors stand at 3) |
| `bubble` | yes | `alert`, `dots`, `heart`, `drop` |
| `fire` | no | `normal`, `low`, `out` |
| `eyes` | no | `open`, `closed` |
| `mist`, `quake`, `light` | no | empty (the Mist one step closer, the ground shakes, a flash of light) |
| `silence` | no | seconds without a button, above 0 and at most 2 |
| `write` | no | empty; the next `line` is written letter by letter in the title font |

`DataLoader` (through `Dialogues`) refuses an unknown kind, action, actor or value, an `answer` without
a two-button choice above, and a second two-button choice in a scene. The display looks up backdrops and
pictures; no new monster sprite.
