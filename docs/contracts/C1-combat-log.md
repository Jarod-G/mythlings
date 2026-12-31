# C1 — Combat input and log

| | |
| --- | --- |
| Owner | `jarod` (core) |
| Consumers | `quentin` (placement E2-2, orders UI E2-5, replay scene E2-1, simulator E9-1, server re-simulation later) |
| Version | 9 (input: 9 adds the level `rule` and the events `wind`, `hide`, `reveal`; 8 adds the Veillée `vigil` powers and unit `health`; 7 turns duos on and the log gains the `duo` event; 6 adds the Storyteller bonus; 2 added `stars` and `relics`, 3 `talents`, 4 `affix`, 5 unique relics; 4 also adds the `phase` event; the log stays version 1) |
| Status | Version 4 frozen once its contract PR is approved; changes go through a contract PR (see `docs/AGENTS.md`) |

The core takes a **combat input**, simulates the fight, and returns a **combat log**. The display never
computes anything: it only replays the log. Same input → same log, event by event (determinism rule of
`CLAUDE.md`).

Both are plain `Dictionary` / `Array` values with `String` keys, made only of JSON types (string, number,
bool, null, array, object), so they can be saved, sent and diffed as JSON. In GDScript, numbers read back
from JSON are `float`: compare with `int(...)` where an integer is expected.

Validator: `core/combat/combat_log_validator.gd` (`CombatLogValidator.validate_input(input)` and
`.validate_log(combat_log, input, time_limit)`) checks everything this document says, including that HP,
shield and energy add up and that every status expires with a `remove`. Either side can use it in its tests.

Example: [`tests/fixtures/combat/c1_example_input.json`](../../tests/fixtures/combat/c1_example_input.json)
and [`c1_example_log.json`](../../tests/fixtures/combat/c1_example_log.json), copied at the end of this
document. The fixture files are the canonical copy.

## 1. Grid and unit identifiers

- Each side has a grid of **2 rows × 3 columns**. `row`: `0` = front, `1` = back. `col`: `0`, `1`, `2`.
- Columns face each other: player `col 0` faces enemy `col 0`. Seen from the player (bottom of the screen),
  `col 0` is on the left for both sides.
- A **cell** is `side` + `row` + `col`. `side` is `"player"` or `"enemy"`.
- Each unit gets a **uid** from its position in the input team array: `p0`…`p4` for the player, `e0`…`e4`
  for the enemy. Two units may share a `monster_id` (two copies of the same monster); their uids differ.

## 2. Combat input

```
{
  "version": 1,
  "mode": "tower",
  "seed": 20261128,
  "teams": {
    "player": [ <unit>, <unit>, <unit>, <unit>, <unit> ],
    "enemy":  [ <unit>, ... ]
  }
}
```

| Key | Type | Values |
| --- | --- | --- |
| `version` | int | `1` to `9`. Version 9 adds the optional top-level `rule` (below). Version 8 adds the top-level `vigil` and the unit key `health` (§2, below). Version 7 turns duos on (§3.5); lower versions have none. Version 6 adds the optional top-level key `storyteller`. Version 5 allows `{"unique": <id>}` in `relics`. Version 2 adds the optional unit keys `stars` and `relics`, version 3 adds `talents`. Lower versions stay valid and never carry the later keys. Version 4 adds `affix` and boss phases. |
| `mode` | string | `"tower"`: reaching the time limit is a defeat. `"boss"`: reaching the time limit ends scoring and the `end` event carries a `score`. Which game mode uses which rule is decided on the core side, not by this contract. |
| `affix` | string, optional | Version 4, `"boss"` mode only: id of the week's Mist affix, from the affix data (E6-7). |
| `storyteller` | object, optional | Version 6. The Storyteller gear bonus of each side, below. Absent = no bonus (Balanced modes, PvE enemies). |
| `seed` | int | Seed of the fight's `Rng`. Only breaks exact ties. |
| `teams.player` | array | Exactly **5** units, one cell left empty. |
| `teams.enemy` | array | **1 to 5** units (5 for regular fights, fewer for bosses). |

A `<unit>`:

| Key | Type | Required | Values |
| --- | --- | --- | --- |
| `monster_id` | string | yes | Id in `monsters.csv` (or `enemies.csv` when `source` says so), see contract C2. |
| `source` | string | no, default `"monsters"` | `"monsters"` or `"enemies"`. |
| `level` | int | yes | ≥ 1. |
| `row` | int | yes | `0` (front) or `1` (back). |
| `col` | int | yes | `0`, `1` or `2`. Two units of a side never share a cell. |
| `stars` | int | no, default `0` | Version 2. Awakening, `0` to `5`. |
| `relics` | array of 2 | no, default `[null, null]` | Version 2. One entry per slot, the format of contract C3: `null` or `{"stat": <stat>, "plus": 0..10}`, with `<stat>` an id of `data/relic_stats.csv` (`"hp"`, `"atk"`, `"def"`, `"spd"`). Version 5: also `{"unique": <id>}`, at most one per unit. |
| `talents` | array of 3 | no, default `[null, null, null]` | Version 3. One entry per tier, the format of contract C3: `null` or the id of a `data/talents.csv` row of the monster's role and of that tier. |
| `orders` | object | no | Pre-combat orders, below. A missing key takes its default. |

`orders`:

| Key | Default | Values |
| --- | --- | --- |
| `target` | `"closest"` | `"closest"`, `"weakest"` (lowest current HP), `"back_row"`, `"support"` (enemy with the Support role). |
| `ultimate` | `"asap"` | `"asap"` (as soon as energy is full), `"boss_below_50"` (once the boss is below 50 % HP), `"ally_below_30"` (once an ally is below 30 % HP). |

Orders are preferences: targeting rules (melee, protected back row) still apply, and the engine falls back
to `closest` when the preferred target cannot be reached. Their exact behaviour belongs to E1-5 (#11).

**Version 2** (E4-4, #24). The caller copies `level`, `stars` and `relics` from the owned monster
(`PlayerState.get_monster`) and never computes stats: the core applies the bonuses (`Upgrades`), so a
`spawn` event's `hp` and `max_hp` already include them. `stars` and `relics` are only allowed on a unit
whose `source` is `"monsters"`. The `<log>` keeps `"version": 1`: no event or key changes.

**Version 3** (E4-7, #62). Same rules for `talents`: the caller copies it from the owned monster, the core
applies it (`Talents`), a talent that raises a stat shows in the `spawn` event's `hp` and `max_hp`, and the
key is only allowed on a `"monsters"` unit. An id that is not a talent of the monster's role at that tier is
an invalid input. Effects at the start of the fight (shield, energy) emit the usual `shield` / `energy`
events at `t = 0` with the reason or cause `"passive"`. No new event, key or value: the `<log>` keeps
`"version": 1`.

**Version 5** (E13-8, #392). A `relics` entry may be `{"unique": <id>}` with `<id>` from the unique relic data; an
unknown id, or two on one unit, is an invalid input. The core applies its fixed effect through the existing
events (`shield`, `energy`, `heal`…), with the reason or cause `"relic"`. A replay that does not know `"relic"`
shows the event as usual. No new event type: the `<log>` keeps `"version": 1`.

**Version 4** (E6-7, #45). A boss fight may name an `affix`; the core applies it, its effects use the
cause or reason `"affix"`. In a version 4 fight a Titan changes phase when its HP falls to the phase
thresholds (data): one `phase` event per new phase, 2 then 3, whose effects use the cause or reason
`"phase"`. Which units are Titans and what affixes and phases do is core data, not this contract. Lower
versions never carry `affix` and never produce `phase` events. A replay may ignore `phase`: every HP,
shield, energy and status change still comes as its own event.

**Version 6** (E16-3, #589). The Storyteller gear bonus. The top-level key `storyteller` is `{"player": <bonus>, "enemy": <bonus>}`, each side optional. Enemies of PvE fights never carry one; an Arena defender carries its owner's, sent as `enemy`. Balanced modes send no `storyteller` (the caller's rule, not checked here). `<bonus>` (the shape `PlayerState.get_storyteller_bonus()` returns, C3 v11):

```
{"main": {"atk": <int>, "hp": <int>, "def": <int>, "spd": <int>, "skill_power": <int>},
 "unique": [{"effect": "<effect id>", "value": <int>}, ...],
 "milestones": [{"slot": "<slot id>", "level": 5 | 10}, ...]}
```

Integers only. `main` values are **per mille** added to 1000 (`70` = +7 %); each key is optional, default 0, range 0 to 1000. `unique` values are per mille too, except `start_energy` (energy points, 0 to 100); the same effect twice is summed. `milestones` is display only (the glow of the Storyteller): the engine ignores it, the stat bonus of a milestone is already inside `main` and `unique`. An unknown key, an unknown effect id, a negative or too large value, or a non-integer is an invalid input.

*Application order*, to **every unit of that side** at spawn, after level, stars, relics, talents, unique relics and lineage/link bonuses: `stat = (stat × (1000 + main[stat]) + 500) / 1000` in integer arithmetic for `atk`, `hp`, `def`, `spd`, in that order; the `spawn` event's `hp` and `max_hp` include it. `skill_power` scales the damage and the healing of an ultimate with the same formula, never basic attacks or passives. The unique effects below then act as team-wide passives of that side.

| Effect id | Per mille of | Resolution |
| --- | --- | --- |
| `crit_chance` | chance | Each damage instance of a basic attack or ultimate rolls `Rng.int_range(0, 999) < value`; a crit deals ×1.5 (data, `balance.csv`). The `damage` event carries `"crit": true`. |
| `armor_pierce` | the target's DEF | The target's DEF counts `value` ‰ lower for that damage. |
| `boss_damage` | damage | Extra damage against a unit whose source is a boss or a Titan. |
| `heal_bonus` | healing | Healing received is higher (same effect as the unique relic). |
| `start_shield` | max HP | Shield at `t = 0`, cause `"gear"` (same as the relic). |
| `regeneration` | max HP | Heals `value` ‰ of max HP every regeneration tick (interval in `balance.csv`), cause `"gear"`. |
| `dodge` | chance | Each incoming damaging hit rolls the Rng; a dodged hit gives a `damage` event of amount 0 with `"dodged": true`. |
| `status_resist` | chance | Each incoming status rolls the Rng; a resisted status gives no `status` event. |
| `area_reduction` | damage | Less damage from hits that touch several targets. |
| `start_energy` | energy points | Energy at `t = 0`, cause `"gear"`. |
| `first_turn_speed` | delay | The first action of each unit comes `value` ‰ sooner. |
| `counter_chance` | chance | After a melee hit it receives and survives, the unit rolls the Rng and strikes back once with a basic attack (an `action` with `"counter": true`); a counter is never countered. |
| `energy_per_hit` | energy | Energy gained when the unit hits is higher. |
| `effect_duration` | duration | Statuses the unit applies last longer. |
| `main_element_damage` | damage | Extra damage for the units of the element most present in that side's team (ties: flame, tide, sylve, rock, storm, frost, light, mist). |

*Determinism*: rolls use the fight's `Rng` in event order, and only when the matching value is above 0, so a fight without a `storyteller` key, or with one that holds none of these effects, is identical to the same fight at version 5. Same seed and same input give the same fight; replays and score checks are unchanged. New optional event keys `crit`, `dodged`, `counter` and the cause `"gear"` are ignored by a replay that does not know them: the `<log>` keeps `"version": 1`. The numbers behind each effect are balance data (E16-8).

**Version 9** (#1041). The optional top-level key `rule` is `{"id", "value"}` (int 1 to 60), the rule of a campaign level. `wind`: every `value` s the living player units swap rows; a `wind` event (`actor` null, `targets` = the units moved, each with its **new** cell) comes before anything that uses the new cells; later refs carry them. `hidden`: the last enemy cannot be targeted for `value` s; a `hide` event at `t = 0` and a `reveal` event when it shows (time up, a hit on its cell, or no other enemy left), both with `actor` null and one target. `bridge`: the player team has 1 to `value` units (at most 5). The `<log>` keeps `"version": 1`; a replay may ignore the three events.

**Version 8** (#1039). A Veillée fight. A player unit may carry `"health"` (int 1 to 1000, per mille of max HP): it spawns with `hp = max(1, max_hp * health / 1000)`, so `hp` may be below `max_hp` in its `spawn`. The top-level key `vigil` is a list of `{"effect", "value"}` (int 1 to 1000) applied to the player side only: stats and gear effects (`atk`, `hp`, `def`, `spd`, `all_stats`, `start_shield`, `start_energy`, `regeneration`, `crit_chance`, `counter_chance`) resolve like the version 6 ones; `lifesteal`, `double_ultimate`, `death_heal`, `cheat_death`, `death_energy`, `splash`, `ultimate_share` and `burn` use the existing events with the cause or reason `"vigil"`. A `burn` is a `damage` with a `null` actor, and the death it causes has `by: null`. No new event type: the `<log>` keeps `"version": 1`.

Later versions come through a new contract PR that bumps `version`.

## 3. Combat log

```
{ "version": 1, "events": [ <event>, ... ] }
```

### 3.1 Common keys

Every event has these four keys, always present:

| Key | Type | Meaning |
| --- | --- | --- |
| `t` | float | Simulated time in seconds, from `0` to the time limit (60 s, read from `data/`). |
| `type` | string | One of the 11 types below. |
| `actor` | `<ref>` or `null` | Who does it (see each type). `null` for effects with no source unit and for `end`. |
| `targets` | array of `<ref>` | Who it applies to. Empty when the type has no target. |

A `<ref>` names a unit and its cell: `{"uid": "p4", "side": "player", "row": 0, "col": 2}`. The cell is the
one the unit spawned on (units do not move in version 1).

### 3.2 Ordering rules

1. Events are in array order; `t` never decreases.
2. All `spawn` events come first, at `t = 0`, in uid order (`p0`…`p4`, then `e0`…).
3. Start-of-fight effects (lineage shields, starting energy…) follow, still at `t = 0`.
4. Within one action, at the same `t`: `action` or `ultimate` first, then its `damage` / `heal` / `shield` /
   `status` events, then the `energy` events, then the `death` events it caused.
5. A KO unit never acts, and no effect targets it after its `death`. Its statuses end silently with it, and
   it does not gain `hit_taken` energy from the blow that KOs it.
6. **Status expiry**: a status that reaches the end of its `duration` (at `t` of its `apply` + `duration`)
   gets a `status` event with `op: "remove"`, `actor: null` and the `cause` of its `apply`, at that `t`. Removals
   due at a given `t` come before every other event at that `t`. A `remove` always follows an `apply` of the
   same status on the same unit, and never comes after its expiry (it may come earlier, when a skill ends it).
   Exceptions: no `remove` on KO (rule 5), and none for a status still running at `end`.
7. A `phase` event (version 4) follows the effect events of the action that crossed the threshold, at the
   same `t`; the effects of the new phase come after it. A KO boss changes no phase.
8. Exactly one `end` event, last.

The replay scene can group events by `t` and animate each group as one beat.

### 3.3 Event types

| `type` | `actor` | `targets` | Extra keys |
| --- | --- | --- | --- |
| `spawn` | the unit | `[]` | `monster_id`, `level`, `hp`, `max_hp` (equal at spawn), `energy`, `max_energy`, `shield` |
| `action` | attacker | chosen target(s) | none: a **basic attack** starts, its effects follow |
| `ultimate` | caster | chosen target(s) | `skill_id`: an **ultimate** starts, its effects follow |
| `damage` | source or `null` | 1 unit | `cause`, `amount`, `absorbed`, `hp`, `shield`, `effectiveness` |
| `heal` | source or `null` | 1 unit | `cause`, `amount`, `hp` |
| `shield` | source or `null` | 1 unit | `cause`, `amount`, `shield` |
| `status` | source or `null` | 1 unit | `cause`, `status`, `op`, `duration` (seconds, `apply` only) |
| `energy` | source or `null` | 1 unit | `reason`, `delta`, `energy` |
| `death` | the KO unit | `[]` | `by`: uid of the unit that dealt the final blow, or `null` |
| `phase` | the boss | `[]` | `phase`: `2` or `3` (version 4) |
| `end` | `null` | `[]` | `winner`, `reason`, `duration`, `score` (boss mode only) |
| `duo` | `monster_a` of the link | chosen target(s) | version 7: a **duo** starts, its effects follow: `link_id`, `partner` (`<ref>` of `monster_b`) |

An area effect produces one effect event per unit hit, all at the same `t`. For `energy`, `actor` is the
unit whose action caused the change (the attacker for both `basic_attack` and `hit_taken`) and the target is
the unit whose energy changes.

Values:

- `hp`, `shield`, `energy` are the target's values **after** the event, so the replay never computes.
- `damage.amount`: damage after type chart and defence; `absorbed` is the part taken by the shield.
  HP loss = `amount − absorbed`, HP never below 0. `amount` may be greater than the HP left.
  A cancelled hit (Wandering Spirits) is a `damage` with `amount` 0.
- `heal.amount`: HP actually restored; `hp` never above `max_hp`.
- `shield.amount`: shield added; `shield` is the new total.
- `energy.delta`: signed change (`+25` basic attack, `+10` hit taken, `-100` at cast, negative for a drain);
  `energy` is the new total, from 0 to the unit's `max_energy` (given by its `spawn`, read from `data/`).

Closed value sets (version 1):

| Key | Values |
| --- | --- |
| `cause` | `"basic"`, `"ultimate"`, `"passive"`, `"lineage"`, `"link"` (hidden link), `"affix"`, `"phase"`, `"relic"` (version 5), `"duo"` (version 7) |
| `effectiveness` | `"advantage"`, `"neutral"`, `"disadvantage"` (type chart, for the display) |
| `status` | `"stun"`, `"slow"`, `"taunt"` |
| `op` | `"apply"`, `"remove"` |
| `energy.reason` | `"basic_attack"`, `"hit_taken"`, `"ultimate_cast"`, `"drain"`, `"skill"`, `"passive"`, `"lineage"`, `"affix"`, `"phase"` |
| `end.winner` | `"player"`, `"enemy"`, `"none"` |
| `end.reason` | `"all_ko"`, `"time_limit"`, `"scoring_end"` |

New statuses are added by a contract PR.

### 3.4 `end`

| Case | `winner` | `reason` | `score` |
| --- | --- | --- | --- |
| One side has no unit left | the side still standing | `"all_ko"` | boss mode only |
| Time limit, `tower` mode | `"enemy"` | `"time_limit"` | — |
| Time limit, `boss` mode | `"none"` | `"scoring_end"` | yes |

- `duration` equals the event's `t`.
- `score` (int, boss mode only): total damage dealt to the enemy side. It is on every `end` in boss mode,
  including a player defeat by `all_ko`.

```json
{"t": 60.0, "type": "end", "actor": null, "targets": [], "winner": "none", "reason": "scoring_end", "duration": 60.0, "score": 18240}
```

### 3.5 Duos (version 7)

An active hidden link (`data/hidden_links.csv`, same adjacency rule as its start shield) launches its duo
**once per fight**, at the `t` of the ultimate that makes the second of the two monsters have cast one,
after all the effect events of that ultimate. Both must be alive then, otherwise the duo waits for nothing
and never fires. Enemy links fire too.

- One `duo` event, then its effect events (`damage`, `heal`, `shield`, `status`, `energy`, `death`) with the
  cause or energy reason `"duo"`, at the same `t`. A duo gives no energy to its two monsters for casting.
- Two duos due at the same `t` fire in `hidden_links.csv` order, the player's side first.
- Which effect each link has is core data, not this contract.
- `version` of the `<log>` stays `1`: old logs are unchanged and stay readable, and a replay that does not
  know `duo` still shows its effects. An input of version 6 or lower gives the same log as before, so
  replays and server score checks of past fights are unchanged.

## 4. Complete example

A short tower fight: the player's level 5 team beats five level 1 Hollows in 3 simulated seconds. It uses
all 10 event types: a lineage shield and starting energy at `t = 0`, a shield absorbing a hit, a Stalker
reaching the back row, a passive heal, an area ultimate with a stun that then expires, and the energy reset at cast.
Monster ids and numbers are illustrative, not balance data.

### Input (`tests/fixtures/combat/c1_example_input.json`)

```json
{
	"version": 1,
	"mode": "tower",
	"seed": 20261128,
	"teams": {
		"player": [
			{"monster_id": "ember_fox", "level": 5, "row": 0, "col": 0},
			{"monster_id": "granite_ram", "level": 5, "row": 0, "col": 1,
				"orders": {"target": "closest", "ultimate": "asap"}},
			{"monster_id": "lantern_wisp", "level": 5, "row": 1, "col": 0,
				"orders": {"target": "weakest", "ultimate": "asap"}},
			{"monster_id": "tide_sprite", "level": 5, "row": 1, "col": 1,
				"orders": {"target": "closest", "ultimate": "ally_below_30"}},
			{"monster_id": "storm_hare", "level": 5, "row": 0, "col": 2,
				"orders": {"target": "weakest"}}
		],
		"enemy": [
			{"monster_id": "hollow_moth", "level": 1, "row": 0, "col": 0},
			{"monster_id": "hollow_moth", "level": 1, "row": 0, "col": 1},
			{"monster_id": "hollow_crab", "level": 1, "row": 0, "col": 2},
			{"monster_id": "hollow_wisp", "level": 1, "row": 1, "col": 0},
			{"monster_id": "hollow_owl", "level": 1, "row": 1, "col": 2}
		]
	}
}
```

### Log (`tests/fixtures/combat/c1_example_log.json`)

```json
{
	"version": 1,
	"events": [
		{"t": 0.0, "type": "spawn", "actor": {"uid": "p0", "side": "player", "row": 0, "col": 0}, "targets": [],
			"monster_id": "ember_fox", "level": 5, "hp": 300, "max_hp": 300, "energy": 0, "max_energy": 100, "shield": 0},
		{"t": 0.0, "type": "spawn", "actor": {"uid": "p1", "side": "player", "row": 0, "col": 1}, "targets": [],
			"monster_id": "granite_ram", "level": 5, "hp": 400, "max_hp": 400, "energy": 0, "max_energy": 100, "shield": 0},
		{"t": 0.0, "type": "spawn", "actor": {"uid": "p2", "side": "player", "row": 1, "col": 0}, "targets": [],
			"monster_id": "lantern_wisp", "level": 5, "hp": 220, "max_hp": 220, "energy": 0, "max_energy": 100, "shield": 0},
		{"t": 0.0, "type": "spawn", "actor": {"uid": "p3", "side": "player", "row": 1, "col": 1}, "targets": [],
			"monster_id": "tide_sprite", "level": 5, "hp": 260, "max_hp": 260, "energy": 0, "max_energy": 100, "shield": 0},
		{"t": 0.0, "type": "spawn", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2}, "targets": [],
			"monster_id": "storm_hare", "level": 5, "hp": 280, "max_hp": 280, "energy": 0, "max_energy": 100, "shield": 0},
		{"t": 0.0, "type": "spawn", "actor": {"uid": "e0", "side": "enemy", "row": 0, "col": 0}, "targets": [],
			"monster_id": "hollow_moth", "level": 1, "hp": 60, "max_hp": 60, "energy": 0, "max_energy": 100, "shield": 0},
		{"t": 0.0, "type": "spawn", "actor": {"uid": "e1", "side": "enemy", "row": 0, "col": 1}, "targets": [],
			"monster_id": "hollow_moth", "level": 1, "hp": 80, "max_hp": 80, "energy": 0, "max_energy": 100, "shield": 0},
		{"t": 0.0, "type": "spawn", "actor": {"uid": "e2", "side": "enemy", "row": 0, "col": 2}, "targets": [],
			"monster_id": "hollow_crab", "level": 1, "hp": 60, "max_hp": 60, "energy": 0, "max_energy": 100, "shield": 0},
		{"t": 0.0, "type": "spawn", "actor": {"uid": "e3", "side": "enemy", "row": 1, "col": 0}, "targets": [],
			"monster_id": "hollow_wisp", "level": 1, "hp": 50, "max_hp": 50, "energy": 0, "max_energy": 100, "shield": 0},
		{"t": 0.0, "type": "spawn", "actor": {"uid": "e4", "side": "enemy", "row": 1, "col": 2}, "targets": [],
			"monster_id": "hollow_owl", "level": 1, "hp": 50, "max_hp": 50, "energy": 0, "max_energy": 100, "shield": 0},

		{"t": 0.0, "type": "shield", "actor": null, "targets": [{"uid": "p1", "side": "player", "row": 0, "col": 1}],
			"cause": "lineage", "amount": 60, "shield": 60},
		{"t": 0.0, "type": "energy", "actor": null, "targets": [{"uid": "p2", "side": "player", "row": 1, "col": 0}],
			"reason": "lineage", "delta": 30, "energy": 30},
		{"t": 0.0, "type": "energy", "actor": null, "targets": [{"uid": "p4", "side": "player", "row": 0, "col": 2}],
			"reason": "lineage", "delta": 30, "energy": 30},

		{"t": 0.8, "type": "action", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2},
			"targets": [{"uid": "e3", "side": "enemy", "row": 1, "col": 0}]},
		{"t": 0.8, "type": "damage", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2},
			"targets": [{"uid": "e3", "side": "enemy", "row": 1, "col": 0}],
			"cause": "basic", "amount": 50, "absorbed": 0, "hp": 0, "shield": 0, "effectiveness": "neutral"},
		{"t": 0.8, "type": "energy", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2},
			"targets": [{"uid": "p4", "side": "player", "row": 0, "col": 2}],
			"reason": "basic_attack", "delta": 25, "energy": 55},
		{"t": 0.8, "type": "death", "actor": {"uid": "e3", "side": "enemy", "row": 1, "col": 0}, "targets": [],
			"by": "p4"},

		{"t": 1.0, "type": "action", "actor": {"uid": "e0", "side": "enemy", "row": 0, "col": 0},
			"targets": [{"uid": "p0", "side": "player", "row": 0, "col": 0}]},
		{"t": 1.0, "type": "damage", "actor": {"uid": "e0", "side": "enemy", "row": 0, "col": 0},
			"targets": [{"uid": "p0", "side": "player", "row": 0, "col": 0}],
			"cause": "basic", "amount": 30, "absorbed": 0, "hp": 270, "shield": 0, "effectiveness": "neutral"},
		{"t": 1.0, "type": "energy", "actor": {"uid": "e0", "side": "enemy", "row": 0, "col": 0},
			"targets": [{"uid": "e0", "side": "enemy", "row": 0, "col": 0}],
			"reason": "basic_attack", "delta": 25, "energy": 25},
		{"t": 1.0, "type": "energy", "actor": {"uid": "e0", "side": "enemy", "row": 0, "col": 0},
			"targets": [{"uid": "p0", "side": "player", "row": 0, "col": 0}],
			"reason": "hit_taken", "delta": 10, "energy": 10},

		{"t": 1.1, "type": "action", "actor": {"uid": "p0", "side": "player", "row": 0, "col": 0},
			"targets": [{"uid": "e0", "side": "enemy", "row": 0, "col": 0}]},
		{"t": 1.1, "type": "damage", "actor": {"uid": "p0", "side": "player", "row": 0, "col": 0},
			"targets": [{"uid": "e0", "side": "enemy", "row": 0, "col": 0}],
			"cause": "basic", "amount": 60, "absorbed": 0, "hp": 0, "shield": 0, "effectiveness": "advantage"},
		{"t": 1.1, "type": "energy", "actor": {"uid": "p0", "side": "player", "row": 0, "col": 0},
			"targets": [{"uid": "p0", "side": "player", "row": 0, "col": 0}],
			"reason": "basic_attack", "delta": 25, "energy": 35},
		{"t": 1.1, "type": "death", "actor": {"uid": "e0", "side": "enemy", "row": 0, "col": 0}, "targets": [],
			"by": "p0"},

		{"t": 1.2, "type": "action", "actor": {"uid": "e1", "side": "enemy", "row": 0, "col": 1},
			"targets": [{"uid": "p1", "side": "player", "row": 0, "col": 1}]},
		{"t": 1.2, "type": "damage", "actor": {"uid": "e1", "side": "enemy", "row": 0, "col": 1},
			"targets": [{"uid": "p1", "side": "player", "row": 0, "col": 1}],
			"cause": "basic", "amount": 20, "absorbed": 20, "hp": 400, "shield": 40, "effectiveness": "neutral"},
		{"t": 1.2, "type": "energy", "actor": {"uid": "e1", "side": "enemy", "row": 0, "col": 1},
			"targets": [{"uid": "e1", "side": "enemy", "row": 0, "col": 1}],
			"reason": "basic_attack", "delta": 25, "energy": 25},
		{"t": 1.2, "type": "energy", "actor": {"uid": "e1", "side": "enemy", "row": 0, "col": 1},
			"targets": [{"uid": "p1", "side": "player", "row": 0, "col": 1}],
			"reason": "hit_taken", "delta": 10, "energy": 10},

		{"t": 1.6, "type": "action", "actor": {"uid": "p2", "side": "player", "row": 1, "col": 0},
			"targets": [{"uid": "e2", "side": "enemy", "row": 0, "col": 2}]},
		{"t": 1.6, "type": "damage", "actor": {"uid": "p2", "side": "player", "row": 1, "col": 0},
			"targets": [{"uid": "e2", "side": "enemy", "row": 0, "col": 2}],
			"cause": "basic", "amount": 40, "absorbed": 0, "hp": 20, "shield": 0, "effectiveness": "neutral"},
		{"t": 1.6, "type": "energy", "actor": {"uid": "p2", "side": "player", "row": 1, "col": 0},
			"targets": [{"uid": "p2", "side": "player", "row": 1, "col": 0}],
			"reason": "basic_attack", "delta": 25, "energy": 55},
		{"t": 1.6, "type": "energy", "actor": {"uid": "p2", "side": "player", "row": 1, "col": 0},
			"targets": [{"uid": "e2", "side": "enemy", "row": 0, "col": 2}],
			"reason": "hit_taken", "delta": 10, "energy": 10},

		{"t": 1.8, "type": "action", "actor": {"uid": "e2", "side": "enemy", "row": 0, "col": 2},
			"targets": [{"uid": "p4", "side": "player", "row": 0, "col": 2}]},
		{"t": 1.8, "type": "damage", "actor": {"uid": "e2", "side": "enemy", "row": 0, "col": 2},
			"targets": [{"uid": "p4", "side": "player", "row": 0, "col": 2}],
			"cause": "basic", "amount": 25, "absorbed": 0, "hp": 255, "shield": 0, "effectiveness": "neutral"},
		{"t": 1.8, "type": "energy", "actor": {"uid": "e2", "side": "enemy", "row": 0, "col": 2},
			"targets": [{"uid": "e2", "side": "enemy", "row": 0, "col": 2}],
			"reason": "basic_attack", "delta": 25, "energy": 35},
		{"t": 1.8, "type": "energy", "actor": {"uid": "e2", "side": "enemy", "row": 0, "col": 2},
			"targets": [{"uid": "p4", "side": "player", "row": 0, "col": 2}],
			"reason": "hit_taken", "delta": 10, "energy": 65},

		{"t": 2.0, "type": "action", "actor": {"uid": "p3", "side": "player", "row": 1, "col": 1},
			"targets": [{"uid": "e1", "side": "enemy", "row": 0, "col": 1}]},
		{"t": 2.0, "type": "damage", "actor": {"uid": "p3", "side": "player", "row": 1, "col": 1},
			"targets": [{"uid": "e1", "side": "enemy", "row": 0, "col": 1}],
			"cause": "basic", "amount": 15, "absorbed": 0, "hp": 65, "shield": 0, "effectiveness": "neutral"},
		{"t": 2.0, "type": "heal", "actor": {"uid": "p3", "side": "player", "row": 1, "col": 1},
			"targets": [{"uid": "p0", "side": "player", "row": 0, "col": 0}],
			"cause": "passive", "amount": 10, "hp": 280},
		{"t": 2.0, "type": "energy", "actor": {"uid": "p3", "side": "player", "row": 1, "col": 1},
			"targets": [{"uid": "p3", "side": "player", "row": 1, "col": 1}],
			"reason": "basic_attack", "delta": 25, "energy": 25},
		{"t": 2.0, "type": "energy", "actor": {"uid": "p3", "side": "player", "row": 1, "col": 1},
			"targets": [{"uid": "e1", "side": "enemy", "row": 0, "col": 1}],
			"reason": "hit_taken", "delta": 10, "energy": 35},

		{"t": 2.1, "type": "action", "actor": {"uid": "p1", "side": "player", "row": 0, "col": 1},
			"targets": [{"uid": "e1", "side": "enemy", "row": 0, "col": 1}]},
		{"t": 2.1, "type": "damage", "actor": {"uid": "p1", "side": "player", "row": 0, "col": 1},
			"targets": [{"uid": "e1", "side": "enemy", "row": 0, "col": 1}],
			"cause": "basic", "amount": 25, "absorbed": 0, "hp": 40, "shield": 0, "effectiveness": "neutral"},
		{"t": 2.1, "type": "energy", "actor": {"uid": "p1", "side": "player", "row": 0, "col": 1},
			"targets": [{"uid": "p1", "side": "player", "row": 0, "col": 1}],
			"reason": "basic_attack", "delta": 25, "energy": 35},
		{"t": 2.1, "type": "energy", "actor": {"uid": "p1", "side": "player", "row": 0, "col": 1},
			"targets": [{"uid": "e1", "side": "enemy", "row": 0, "col": 1}],
			"reason": "hit_taken", "delta": 10, "energy": 45},

		{"t": 2.2, "type": "action", "actor": {"uid": "e4", "side": "enemy", "row": 1, "col": 2},
			"targets": [{"uid": "p4", "side": "player", "row": 0, "col": 2}]},
		{"t": 2.2, "type": "damage", "actor": {"uid": "e4", "side": "enemy", "row": 1, "col": 2},
			"targets": [{"uid": "p4", "side": "player", "row": 0, "col": 2}],
			"cause": "basic", "amount": 20, "absorbed": 0, "hp": 235, "shield": 0, "effectiveness": "neutral"},
		{"t": 2.2, "type": "energy", "actor": {"uid": "e4", "side": "enemy", "row": 1, "col": 2},
			"targets": [{"uid": "e4", "side": "enemy", "row": 1, "col": 2}],
			"reason": "basic_attack", "delta": 25, "energy": 25},
		{"t": 2.2, "type": "energy", "actor": {"uid": "e4", "side": "enemy", "row": 1, "col": 2},
			"targets": [{"uid": "p4", "side": "player", "row": 0, "col": 2}],
			"reason": "hit_taken", "delta": 10, "energy": 75},

		{"t": 2.5, "type": "action", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2},
			"targets": [{"uid": "e2", "side": "enemy", "row": 0, "col": 2}]},
		{"t": 2.5, "type": "damage", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2},
			"targets": [{"uid": "e2", "side": "enemy", "row": 0, "col": 2}],
			"cause": "basic", "amount": 50, "absorbed": 0, "hp": 0, "shield": 0, "effectiveness": "neutral"},
		{"t": 2.5, "type": "energy", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2},
			"targets": [{"uid": "p4", "side": "player", "row": 0, "col": 2}],
			"reason": "basic_attack", "delta": 25, "energy": 100},
		{"t": 2.5, "type": "death", "actor": {"uid": "e2", "side": "enemy", "row": 0, "col": 2}, "targets": [],
			"by": "p4"},

		{"t": 2.6, "type": "ultimate", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2},
			"targets": [{"uid": "e1", "side": "enemy", "row": 0, "col": 1}, {"uid": "e4", "side": "enemy", "row": 1, "col": 2}],
			"skill_id": "storm_hare_ultimate"},
		{"t": 2.6, "type": "damage", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2},
			"targets": [{"uid": "e1", "side": "enemy", "row": 0, "col": 1}],
			"cause": "ultimate", "amount": 60, "absorbed": 0, "hp": 0, "shield": 0, "effectiveness": "advantage"},
		{"t": 2.6, "type": "damage", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2},
			"targets": [{"uid": "e4", "side": "enemy", "row": 1, "col": 2}],
			"cause": "ultimate", "amount": 45, "absorbed": 0, "hp": 5, "shield": 0, "effectiveness": "neutral"},
		{"t": 2.6, "type": "status", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2},
			"targets": [{"uid": "e4", "side": "enemy", "row": 1, "col": 2}],
			"cause": "ultimate", "status": "stun", "op": "apply", "duration": 0.3},
		{"t": 2.6, "type": "energy", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2},
			"targets": [{"uid": "p4", "side": "player", "row": 0, "col": 2}],
			"reason": "ultimate_cast", "delta": -100, "energy": 0},
		{"t": 2.6, "type": "energy", "actor": {"uid": "p4", "side": "player", "row": 0, "col": 2},
			"targets": [{"uid": "e4", "side": "enemy", "row": 1, "col": 2}],
			"reason": "hit_taken", "delta": 10, "energy": 35},
		{"t": 2.6, "type": "death", "actor": {"uid": "e1", "side": "enemy", "row": 0, "col": 1}, "targets": [],
			"by": "p4"},

		{"t": 2.9, "type": "status", "actor": null, "targets": [{"uid": "e4", "side": "enemy", "row": 1, "col": 2}],
			"cause": "ultimate", "status": "stun", "op": "remove"},

		{"t": 3.0, "type": "action", "actor": {"uid": "p0", "side": "player", "row": 0, "col": 0},
			"targets": [{"uid": "e4", "side": "enemy", "row": 1, "col": 2}]},
		{"t": 3.0, "type": "damage", "actor": {"uid": "p0", "side": "player", "row": 0, "col": 0},
			"targets": [{"uid": "e4", "side": "enemy", "row": 1, "col": 2}],
			"cause": "basic", "amount": 30, "absorbed": 0, "hp": 0, "shield": 0, "effectiveness": "neutral"},
		{"t": 3.0, "type": "energy", "actor": {"uid": "p0", "side": "player", "row": 0, "col": 0},
			"targets": [{"uid": "p0", "side": "player", "row": 0, "col": 0}],
			"reason": "basic_attack", "delta": 25, "energy": 60},
		{"t": 3.0, "type": "death", "actor": {"uid": "e4", "side": "enemy", "row": 1, "col": 2}, "targets": [],
			"by": "p0"},

		{"t": 3.0, "type": "end", "actor": null, "targets": [],
			"winner": "player", "reason": "all_ko", "duration": 3.0}
	]
}
```
