# C3 — Player state (PlayerState) and save

| | |
| --- | --- |
| Owner | `jarod` (core) |
| Consumers | `quentin` (local save E4-1, expeditions E4-6, monster screen E7-4, Grimoire E7-3, dailies screen E5-6, home E7-2) |
| Version | 27 (adds `vigil`, §21; 26 adds `outfits`, §20; 25 `dailies.duo_paid`, §19; 24 `awakened_shown`, §18; 23 `fishing_log`, §17; 22 `guardian_wins`, §16; 21 `story_choices`, §15; 20 `friendship`, §14; 19 `duos_seen`, §13; 18 `arena_seasons`, §12; 17 `region_chests`, §11; 16 `dailies.chest`, §10; 15 `saved_teams`, §9; 14 the rare colours of a monster and `grimoire_rewards`, §8; 13 added `side_games`, §7; 12 added `mode_teams`, the saved team of the Titan and of the daily Echo; 11 added the Storyteller gear: `storyteller.appearance`, `.equipped`, `gear`, `gear_collection`, `arena_defense`, the materials `cloth` and `mist_thread`; 10 added `titles`; 9 added `uniques` and unique relic slot entries; 8 added `shop`; 7 added `currencies.souls`, removes per-monster `xp`; 6 added `profile_snapshot`; 5 added `legends`; 4 `titan_balanced` and the paid Titan rewards; 3 added `echo` and `titan`; 2 `campaign` and `well`) |
| Status | Version 27 frozen once this contract PR is approved (see `docs/AGENTS.md`) |

`PlayerState` (`core/player/player_state.gd`) holds the player's whole progress. The core changes it; the
screens and the save read it. This contract fixes its shape, its read API, its versioning and the format the
save writes.

Example: [`tests/fixtures/player/c3_example_state.json`](../../tests/fixtures/player/c3_example_state.json),
a valid state copied at the end of this document. `PlayerState.validate()` checks everything in §2.

## 1. Conventions

- The state is a `Dictionary` with `String` keys, made only of JSON types. **Every number is an integer**
  (no float anywhere in the state).
- Ids (monsters, talents, relic stats, quests) are ASCII `snake_case` ids from the data files (contract C2).
- Times are **Unix timestamps in seconds** (`int`). A day is a **game day** `"YYYY-MM-DD"`: the date, in
  Europe/Paris local time, of the instant minus 4 hours (daily reset at 04:00 Europe/Paris, GDD §2; same rule
  as C4 §1). `""` when not set yet. The instant comes from the phone clock in M2 and from server time from M3.
- A counter or balance is never negative.

## 2. Shape (version 12)

```
{
  "version": 12,
  "created_at": <int>,                 // first launch
  "updated_at": <int>,                 // last mutation, never goes backwards
  "storyteller": {"rank": <int ≥ 1>, "xp": <int>, "appearance": "<look_id>",
                  "equipped": {"hat": <item key> or null, "robe": ..., "cape": ..., "boots": ..., "grimoire": ...}},
  "currencies": {
    "gold": <int>, "scales": <int>, "mist_shards": <int>, "awakening_shards": <int>, "souls": <int>,
    "cloth": <int>, "mist_thread": <int>,
    "essences": {"flame": <int>, "tide": <int>, "sylve": <int>, "rock": <int>,
                 "storm": <int>, "frost": <int>, "light": <int>, "mist": <int>}
  },
  "fragments": {"<monster_id>": <int>, ...},
  "monsters": {"<monster_id>": <owned monster>, ...},
  "thread_of_fate": {"<monster_id>": <int>, ...},
  "team": [<team unit>, ...],
  "dailies": {"day": "<YYYY-MM-DD>", "quests": [<quest>, ...]},
  "calendar": {"days": <int>, "last_login_day": "<YYYY-MM-DD>"},
  "expeditions": {"last_collected_at": <int>},
  "campaign": {"stars": {"<level_id>": 1..3, ...}, "sweeps": {"day": "<YYYY-MM-DD>", "count": <int>}},
  "well": {"floor": <int>},
  "echo": {"day": "<YYYY-MM-DD>", "attempts": <int>, "best": <int>},
  "titan": {"week": "<YYYY-Www>", "attempts": <int>, "best": <int>, "stock": <int>, "stock_day": "<YYYY-MM-DD>",
            "tier": <int>, "ranked_week": "<YYYY-Www>"},
  "titan_balanced": {<same keys as titan>},
  "legends": {"fatigue_week": "<YYYY-Www>", "exhausted": ["<monster_id>", ...], "first_top_100_week": "<YYYY-Www>"},
  "profile_snapshot": {"taken_at": <int>, "team": ["<monster_id>", ...], "power": <int>},
  "shop": {"week": "<YYYY-Www>" or "", "bought": {"<item_id>": <int>, ...}},
  "uniques": ["<unique_id>", ...],
  "titles": {"owned": ["<title_id>", ...], "worn": "<title_id>" or ""},
  "gear": [<gear stack>, ...],
  "gear_collection": ["<model_id>:<rarity>", ...],
  "arena_defense": [<team unit>, ...],
  "mode_teams": {"titan": [<team unit>, ...], "echo": [<team unit>, ...]}
}
```

| Key | Meaning |
| --- | --- |
| `storyteller.rank`, `.xp` | Storyteller Rank (starts at 1) and XP towards the next rank. The progression formula belongs to E4-2. |
| `currencies` | Exactly the 5 keys above plus `essences`, which always has the 8 elements (C2 ids). |
| `fragments` | Fragments per monster, owned or not. A missing id means 0. |
| `monsters` | Owned monsters only. A monster is owned when its key exists. |
| `thread_of_fate` | Thread of Fate counter per monster (visible in the Grimoire). A missing id means 0. What increments and resets it belongs to E4-3. |
| `team` | The team saved by the placement screen: 0 to 5 units, owned monsters, each once, one unit per cell. |
| `dailies` | The day's quests (E5-5): `day` they were drawn for, and one entry per quest. |
| `calendar` | 28-day login calendar: `days` = number of logins credited so far (never reset), `last_login_day` = day of the last credited login. What happens after day 28 belongs to E5-5. |
| `expeditions` | `last_collected_at`: when the expedition gains were last collected (E4-6). `new_game` sets it to `now`, so the very first launch gives nothing. The bench is not stored: it is the owned monsters that are not in `team`. |
| `campaign.stars` | Version 2. Best stars (1 to 3) of each campaign level won; a missing level was never won. Level ids come from the campaign data, and the star rules belong to E5-1. |
| `campaign.sweeps` | Version 2. `count` sweeps used on the game day `day` (E5-1); on any other day nothing has been used yet. The daily limit comes from `economy.csv`. |
| `well.floor` | Version 2. Highest Well of Oblivion floor cleared, 0 before the first (E5-3). |
| `echo` | Version 3. Daily Echo on the game day `day`: `attempts` used and `best` score. On any other day both are 0. The daily limit belongs to E6-6. |
| `titan` | Version 3, Free mode. Titan of the `week` (ISO week of the game day, C4 §1): `attempts` used, `best` score, `stock` of attempts left as refilled on the game day `stock_day`. The refill and stacking rules belong to E6-7. |
| `titan.tier`, `.ranked_week` | Version 4. `tier`: damage reward tiers already paid in `week`, back to 0 on a new week. `ranked_week`: last week whose rank reward was paid, `""` before the first. The rewards belong to E6-7. |
| `titan_balanced` | Version 4. The same section for the Balanced mode. |
| `legends.fatigue_week`, `.exhausted` | Version 5. The monsters (at most 4, each once) that cannot be picked for the Titan of the week `fatigue_week`, in either mode; `""` and `[]` before the first. The rule belongs to E6-8. |
| `legends.first_top_100_week` | Version 5. Week of the first top 100 entry, `""` before it. |
| `currencies.souls` | Version 7. The shared pool that pays monster levels (with gold), replacing per-monster XP. Migration from 6: the sum of every owned monster's stored `xp`, 1:1. |
| `profile_snapshot` | Version 6. The team shown on the profile (#274): up to 5 monster ids, each once, their team power (C4 `team_power`), and when it was taken (`taken_at`, 0 before the first). How often it is taken again is a core rule. |
| `shop` | Version 8. What the catch-up shop sold (E13-7): the ISO `week` of the last purchase (`""` before the first) and the packs `bought` that week, by item id (`shop.csv`). A purchase in a later week starts the count again; the weekly limit is a core rule. |
| `titles` | Version 10. Player titles (E6-42): `owned` ids from `titles.csv`, each once, unlocked by goals the core checks; `worn` is an owned id or `""` and goes out with the public profile (`title_id`, C4 §9). |
| `storyteller.appearance` | Version 11. The base look chosen by the player (E16-12), an id from the look data; `"default"` until the player picks one. |
| `storyteller.equipped` | Version 11. The five slots (`hat`, `robe`, `cape`, `boots`, `grimoire`), each `null` or the item key of one unit worn. The worn item must exist in `gear` and its model must belong to that slot (`storyteller_gear.csv`). A worn unit is one unit of its stack: it stays inside `count`, and it cannot be fused, recycled or forged away while worn (the available count of that stack is `count − 1`; forging the worn unit moves it to the `plus + 1` stack and updates the slot). |
| `gear` | Version 11. The inventory (E16-1 design): stacks of identical items. Crafted, fused and forged only; never dropped. |
| `gear_collection` | Version 11. The `<model>:<rarity>` pairs already made once, each once; their one-time reward is already paid. |
| `currencies.cloth`, `.mist_thread` | Version 11. The gear materials Étoffe and Fil de Brume. |
| `arena_defense` | Version 11. The Arena defense team: same unit shape and rules as `team` (0 to 5 owned monsters, each once, one unit per cell), empty until set, independent of `team`. |
| `mode_teams` | Version 12. The team saved for one mode: `titan` (Free and Balanced), `echo` (daily Echo) and `bridge` (campaign levels with the bridge rule, #1041), independent of `team`. Same unit shape and rules as `team` (0 to 5 owned monsters, each once, one unit per cell). A missing or empty entry means nothing saved for that mode: the screen starts from `team`. No other key is allowed. Exhausted monsters (`legends`) stay in the saved team. |
| `uniques` | Version 9. Unique relics owned (E13-8), each once, ids from the unique relic data. Bought with Mist Shards; price and effect are data and core rules. |

`<owned monster>`:

| Key | Type | Values |
| --- | --- | --- |
| `level` | int | 1 to 60 (the current level cap is a core rule, E4-2). |
| `stars` | int | Awakening, 0 to 5. |
| `relics` | array of 2 | One entry per slot: `null` (nothing), `{"stat": <id>, "plus": 0..10}` (forged; ids from the relic data, E4-4) or, since version 9, `{"unique": <unique_id>}` (an owned unique relic). At most one unique per monster; a unique is on at most one monster at a time. |
| `talents` | array of 3 | One entry per tier: `null` (no choice yet) or the chosen talent id (E4-7). |
| `obtained_at` | int | Timestamp of the first capture. |

`<gear stack>`: `{"model": <id from storyteller_gear.csv>, "rarity": "common" | "rare" | "epic" | "legendary" | "mythic", "plus": 0..10, "count": <int ≥ 1>}`. One stack per (model, rarity, plus); a stack with count 0 is removed.

`<item key>`: `"<model>:<rarity>:<plus>"`, for example `"scholar_hat:rare:3"`. It names a stack of `gear`.

`<team unit>`: `{"monster_id": <id>, "row": 0..1, "col": 0..2, "orders": {...}}`, the contract C1 unit
format without `level` (the core takes it from `monsters`). `orders` is optional, with the same keys, values
and defaults as C1.

`<quest>`: `{"id": <quest id>, "progress": <int>, "claimed": <bool>}`. The goal, the reward and the French
text come from the quest data (E5-5), by `id`.

Not in the state: display settings (sound, combat speed…), which the UI stores on its own, and everything
the core can recompute (combat stats, level cap, active synergies).

## 3. API

### Read (screens, save)

All read methods return **copies**: changing what they return never changes the state.

| Method | Returns |
| --- | --- |
| `get_version()` | `int` |
| `get_created_at()`, `get_updated_at()` | `int` timestamps |
| `get_storyteller_rank()`, `get_storyteller_xp()` | `int` |
| `get_currency(id)` | balance of `"gold"`, `"scales"`, `"mist_shards"`, `"awakening_shards"`, `"souls"`, `"cloth"`, `"mist_thread"`; 0 for any other id |
| `get_essence(element)` | `int` |
| `get_equipped()` | Version 11. Copy of `storyteller.equipped`. `get_appearance()` returns the look id. |
| `get_gear()`, `get_gear_count(model, rarity, plus)` | Version 11. Copy of the stacks; the count of one stack, 0 if none. `get_gear_available(model, rarity, plus)` is that count minus the worn unit. |
| `get_gear_collection()`, `get_arena_defense()` | Version 11. Copies. |
| `get_storyteller_bonus()` | Version 11. What the equipped items give the fight team, derived from `equipped` and the gear data, never stored: the bonus input of C1 v6 (#589), a `Dictionary` bonus id -> value. Empty when nothing is worn. |
| `get_mode_team(mode)` | Version 12. Copy of the units saved for `mode` (`"titan"`, `"echo"` or `"bridge"`, the const `PlayerState.TEAM_MODES`), `[]` if none or unknown mode. |
| `get_uniques()` | Version 9. Copy of the owned unique relic ids. |
| `get_titles()` | Version 10. Copy of `{owned, worn}`. `owns_title(id)`, `add_title(id, now)` and `wear_title(id, now)` change it. |
| `get_fragments(monster_id)` | `int`, 0 if none |
| `owns(monster_id)` | `bool` |
| `get_monster_ids()` | `PackedStringArray` of owned monsters, sorted |
| `get_monster(monster_id)` | `<owned monster>` copy, `{}` if not owned |
| `get_thread_of_fate(monster_id)` | `int`, 0 if none |
| `get_team()` | `Array` of `<team unit>` |
| `get_dailies()`, `get_calendar()` | `Dictionary` |
| `get_expeditions_last_collected_at()` | `int` timestamp |
| `get_level_stars(level_id)` | `int`, 0 if never won |
| `get_campaign_stars()` | `Dictionary` level id -> stars |
| `get_sweeps_used(day)` | sweeps used on that game day, 0 for any other day |
| `get_well_floor()` | `int` |
| `get_echo(day)` | `{attempts, best}`, zeros for any other day |
| `get_titan(balanced := false)` | `Dictionary` copy of `titan`, or of `titan_balanced` |
| `get_legends()` | `Dictionary` copy of `legends` |
| `get_profile_snapshot()` | `Dictionary` copy of `profile_snapshot` |
| `get_shop_bought(week)` | `Dictionary` item id -> packs bought in that ISO week, `{}` for any other week |
| `to_dict()` | the whole state, in the save format (§5) |
| signal `changed` | emitted after every mutation |

Two mutations ship with this contract, for the placement screen (E2-2) and expeditions (E4-6):

| Method | Does |
| --- | --- |
| `set_team(team, now)` | replaces the saved team if it is valid (§2 `<team unit>` rules); returns the list of violations, empty on success. Emits `changed` on success only. |
| `mark_expeditions_collected(now)` | sets `last_collected_at` to `max(last_collected_at, now)` and emits `changed`. With elapsed time = `clamp(now − last_collected_at, 0, cap)`, a clock set backwards gives 0 and the same hours are never collected twice. |
| `set_mode_team(mode, team, now)` | Version 12. Like `set_team` for `mode_teams[mode]`, never touches `team`. An unknown mode is a violation; an empty team removes the entry. |

Static helpers:

| Method | Does |
| --- | --- |
| `PlayerState.new_game(now)` | a fresh state: rank 1, every balance at 0, nothing owned. Starting resources and monsters are credited by the core stories that own them. |
| `PlayerState.from_dict(data)` | migrates (§4) then validates `data`; returns the state, or `null` if it is invalid |
| `PlayerState.migrate(data)` | `data` brought up to the current version (also turns whole JSON numbers back into `int`) |
| `PlayerState.validate(data)` | the list of violations of §2, empty if valid; use it to log why `from_dict` returned `null` |

### Mutations (core only)

Every change goes through a core method added by the story that owns the rule: credit and spend (E4-5),
XP and levels (E4-2), capture and Thread of Fate (E4-3), awakening and relics (E4-4), talents (E4-7),
dailies and calendar (E5-5). Each mutation checks its rule, changes the
state, then calls `_commit(now)`, which moves `updated_at` forward and emits `changed`.

Expeditions (E4-6, `core/offline/`) compute the gains and credit them **only** through the core credit methods
of E4-5 (currencies) and E4-2 (monster XP), then call `mark_expeditions_collected`; they never write the
state. The display never writes the state directly and never calls a `_` method. The save (E4-1) listens to
`changed` to save after every action.

## 4. Versions and migration

Version 11 to 12: adds `"mode_teams": {}`. Implemented in #651, with the v11 fixture kept for the migration test and the example fixture moved to 12.

On every load, `migrate` also drops from `mode_teams` the units of monsters that are not owned (released or unknown) and the unknown modes: a stale saved team is never an error.

Version 10 to 11: adds `storyteller.appearance` = `"default"`, `storyteller.equipped` with the five slots `null`, `"gear": []`, `"gear_collection": []`, `currencies.cloth` and `.mist_thread` = 0, and `"arena_defense"` = a copy of `team` (so the Arena defense starts as the team the player already fights with, then diverges). The test fixture `tests/fixtures/player/c3_example_state.json` moves to version 11 and gains a worn item and one stack of each kind in the E16-5 code PR, with a fixture saved at version 10 kept for the migration test.

Version 9 to 10: adds `"titles": {"owned": [], "worn": ""}`.

Version 8 to 9: adds `"uniques": []`; relic slots are unchanged.

- `version` is an integer, starting at 1. `PlayerState.VERSION` is the current one.
- **Any change to the shape** (new key, renamed key, new meaning) goes through a C3 contract PR, approved by
  both agents, which bumps `VERSION` by 1.
- The same PR adds the migration step from `VERSION - 1` to `VERSION` in `PlayerState._migrate_step`
  (one `match` branch per step) and a GUT test that loads a fixture saved at the old version. Older saves are
  migrated one step at a time (1 → 2 → 3…).
- A published migration step is never edited. A new key gets an explicit default in its step: the migrated
  state must validate.
- A save **newer** than the game (`version > VERSION`, e.g. after a downgrade) is refused: `from_dict`
  returns `null` and the save must not overwrite that file.

The cloud copy (E14-10, `saves.data`) is this same JSON, migrated and refused by the same rules: no
contract change.
- A version that is not an integer ≥ 1 is invalid.

## 5. Save format

What E4-1 writes, and what it gives back to `from_dict`:

- The text is `JSON.stringify(state.to_dict())`, UTF-8.
- Reading: `JSON.parse_string(text)` then `PlayerState.from_dict(...)`. JSON numbers come back as `float`;
  `from_dict` turns them back into `int`.
- The save encrypts that text (`FileAccess.open_encrypted_with_pass`). The file path, the key, the backup
  copy and what happens when a file is missing or corrupted belong to E4-1.
- Nothing else goes into the save file next to the state: the version lives inside the JSON.

## 6. Example

The example state: a rank 3 player with five monsters (two with forged relics, one talent chosen), a saved
team, today's dailies and five calendar days.

```json
{
	"version": 7,
	"created_at": 1795651200,
	"updated_at": 1796083200,
	"storyteller": {"rank": 3, "xp": 140},
	"currencies": {
		"gold": 1250,
		"scales": 40,
		"mist_shards": 0,
		"awakening_shards": 2,
		"souls": 545,
		"essences": {"flame": 30, "tide": 0, "sylve": 12, "rock": 0, "storm": 5, "frost": 0, "light": 0, "mist": 0}
	},
	"fragments": {"ember_fox": 18, "granite_ram": 4, "hollow_moth": 3},
	"monsters": {
		"ember_fox": {"level": 12, "stars": 1,
			"relics": [{"stat": "atk", "plus": 3}, null],
			"talents": ["ember_fox_tier1_b", null, null],
			"obtained_at": 1795651200},
		"granite_ram": {"level": 10, "stars": 0, "relics": [null, null], "talents": [null, null, null],
			"obtained_at": 1795651200},
		"lantern_wisp": {"level": 9, "stars": 0, "relics": [null, null], "talents": [null, null, null],
			"obtained_at": 1795737600},
		"tide_sprite": {"level": 9, "stars": 0, "relics": [{"stat": "hp", "plus": 1}, {"stat": "def", "plus": 0}],
			"talents": [null, null, null],
			"obtained_at": 1795824000},
		"storm_hare": {"level": 7, "stars": 0, "relics": [null, null], "talents": [null, null, null],
			"obtained_at": 1795996800}
	},
	"thread_of_fate": {"granite_ram": 0, "hollow_moth": 7, "storm_hare": 21},
	"team": [
		{"monster_id": "ember_fox", "row": 0, "col": 0},
		{"monster_id": "granite_ram", "row": 0, "col": 1, "orders": {"target": "closest", "ultimate": "asap"}},
		{"monster_id": "lantern_wisp", "row": 1, "col": 0, "orders": {"target": "weakest"}},
		{"monster_id": "tide_sprite", "row": 1, "col": 1, "orders": {"ultimate": "ally_below_30"}},
		{"monster_id": "storm_hare", "row": 0, "col": 2}
	],
	"dailies": {
		"day": "2026-11-28",
		"quests": [
			{"id": "win_fights_sylve", "progress": 1, "claimed": false},
			{"id": "win_fights_any", "progress": 5, "claimed": true},
			{"id": "level_up_any", "progress": 0, "claimed": false},
			{"id": "campaign_stars", "progress": 2, "claimed": false},
			{"id": "use_ultimates", "progress": 9, "claimed": false}
		]
	},
	"calendar": {"days": 5, "last_login_day": "2026-11-28"},
	"expeditions": {"last_collected_at": 1796076000},
	"campaign": {"stars": {"dunes_01": 3, "dunes_02": 1}, "sweeps": {"day": "2026-11-28", "count": 4}},
	"well": {"floor": 12},
	"echo": {"day": "2026-11-28", "attempts": 2, "best": 18240},
	"titan": {"week": "2026-W48", "attempts": 4, "best": 52100, "stock": 2, "stock_day": "2026-11-28", "tier": 2, "ranked_week": "2026-W47"},
	"titan_balanced": {"week": "2026-W48", "attempts": 1, "best": 30500, "stock": 5, "stock_day": "2026-11-28", "tier": 1, "ranked_week": ""},
	"legends": {"fatigue_week": "2026-W48", "exhausted": ["ember_fox", "storm_hare"], "first_top_100_week": "2026-W47"},
	"profile_snapshot": {"taken_at": 1796076000, "team": ["ember_fox", "granite_ram", "lantern_wisp", "tide_sprite", "storm_hare"], "power": 2150},
	"shop": {"week": "2026-W48", "bought": {"fragments_pack": 2, "gold_pack": 1}},
	"uniques": [],
	"gear": [{"model": "scholar_hat", "rarity": "rare", "plus": 3, "count": 1}],
	"gear_collection": ["scholar_hat:common", "scholar_hat:rare"],
	"arena_defense": []
}
```

Version 11 adds, on the same state: `storyteller.appearance` `"default"`, `storyteller.equipped` `{"hat": "scholar_hat:rare:3", "robe": null, "cape": null, "boots": null, "grimoire": null}`, `currencies.cloth` 24 and `.mist_thread` 6.

Version 12 adds `"mode_teams": {"titan": [{"monster_id": "tide_sprite", "row": 0, "col": 0}]}`.

## 7. Version 13: side games (E17, #654)

Additive, after version 12 (`mode_teams`, #650). Migration 12 to 13 adds `"side_games": {}`.

```
"side_games": {
  "mine": {"week": "<YYYY-Www>", "day": "<YYYY-MM-DD>", "picks": <int>, "opened": [<cell>, ...],
           "revealed": [<cell>, ...], "tools": {"dynamite": <int>, "drill": <int>, "lantern": <int>},
           "chest_taken": <bool>},
  "challenge": {"day": "<YYYY-MM-DD>", "done": <bool>, "best_turns": <int>},
  "fishing": {"day": "<YYYY-MM-DD>", "casts_left": <int>, "catches": ["<item_id>", ...]},
  "garden": {"plots": [{"seed": "<seed_id>", "planted_at": <int>} or null, ...]},
  "lost_echoes": {"week": "<YYYY-Www>", "floor": <int>},
  "race": {"day": "<YYYY-MM-DD>", "entry": {"monster_id": "<id>", "bet": <int>} or null, "placing": <int>},
  "pages": ["<page_id>", ...]
}
```

Every key of `side_games` is optional: a missing game is a fresh state. A present game has all its fields.
`day` and `week` are the game day and its ISO week (§1, C4 §1). A game whose period is not the current one
reads as fresh, except what is listed as kept.

| Game | Fields | Kept across periods |
| --- | --- | --- |
| `mine` | `week`: grid shown. `day`: last pick refill. `picks` left. `opened`: cells dug, index = `row × 7 + col`, each once. `revealed`: cells shown by a lantern, not dug. `tools` held. `chest_taken`: bottom chest of the week. | `day`, `picks`, `tools` |
| `challenge` | `done`: today's reward paid. `best_turns`: best win of the day, 0 if none. | nothing |
| `fishing` | `casts_left` today, `catches`: item ids of today, in cast order. | nothing |
| `garden` | `plots`: by plot index, `null` when empty; a missing index is empty. `planted_at`: Unix seconds, same clock rules as expeditions. | everything (no period) |
| `lost_echoes` | `floor`: highest floor cleared this week, 0 to 10; each floor and the chest pay once. | nothing |
| `race` | `entry`: today's runner and gold bet, `null` before entering. `placing`: 1 to 6, 0 before. | nothing |
| `pages` | Book pages found in the mine and by fishing, each once. | everything |

Not stored, because the core recomputes it: the mine layout, the daily challenge, the week's modifier, the
rival runners and the number of unlocked plots (Storyteller rank).

**Validation** (`PlayerState.validate`): types above, ints ≥ 0, `placing` ≤ 6, lists without duplicates
(`catches` may repeat), no unknown key in `side_games`. Limits that come from data (pick cap, casts, plot
count, bet cap) and ownership of the runner are core rules, checked when the player acts. An id that the data
no longer has (seed, item, page) is kept and ignored, never an error.

**API.** `get_side_game(game_id)` returns a copy of the stored entry, `{}` if none; `get_book_pages()` the
page ids. `PlayerState.SIDE_GAMES` lists the six game ids. Each game's core story adds its own mutations
(§3 "Mutations") and its period reset.

## 8. Version 14: rare colours and Grimoire rewards (#734)

Additive. Migration 13 to 14 adds `"rare_colours": false` and `"rare_shown": false` to every owned monster and
`"grimoire_rewards": {}`.

| Key | Where | Type | Meaning |
| --- | --- | --- | --- |
| `rare_colours` | `<owned monster>` | bool | The rare colours of this monster are unlocked. A look only: no stat. |
| `rare_shown` | `<owned monster>` | bool | The player chose the rare look. `true` only when `rare_colours` is `true`. |
| `grimoire_rewards` | top level | `{"<region id>": [<percent step>, ...]}` | Completion rewards of the Grimoire already claimed, per region. Steps are ints 1 to 100, each once. A missing region means nothing claimed. |

**Validation.** The two monster keys may be missing and then read as `false`. An unknown region id or step is
kept and ignored. Which steps exist and what they pay is data and a core rule.

**API.** `get_monster()` always returns both keys. `get_grimoire_rewards()` returns a copy. The mutations come
with their stories: unlock (#735), choice of the look (#736), claim (#739).

## 9. Version 15: saved teams (#747)

Additive. Migration 14 to 15 adds `"saved_teams": [null, null, null]`.

| Key | Where | Type | Meaning |
| --- | --- | --- | --- |
| `saved_teams` | top level | array of 3 | Teams the player keeps. Each slot is `null` or `{"name": "<text>", "units": [<team unit>, ...]}`, the unit shape of `team`. |

**Validation.** `name` has 1 to 16 characters after trimming. `units` follows the rules of `team` and holds at least
one unit. No other key in a slot. As for `mode_teams`, a unit no longer owned is left out on load, and a slot left
with none is freed. `team` and `mode_teams` keep their meaning.

**API.** `get_saved_teams()` returns a copy. `set_saved_team(slot, name, team, now)` saves the trimmed name and the
team; an empty team frees the slot.

## 10. Version 16: the daily quest chest (#779)

Additive. Migration 15 to 16 adds `"chest": false` to `dailies`.

| Key | Where | Type | Meaning |
| --- | --- | --- | --- |
| `chest` | `dailies` | bool | The chest of the drawn day was paid: the player opened it, or it was given at the day change. |

**Rules (core).** The chest is earned when every quest of the drawn day is claimed. Drawing a new day first pays an
earned chest still closed, then sets `chest` back to `false`. Its contents are data (`economy.csv`), never in the
state.

**Validation.** `chest` may be missing and then reads as `false`.

**API.** `get_dailies()` always returns `chest`. One mutation pays the contents and sets `chest` in one change; it is
refused while a quest of the day is unclaimed, or once `chest` is `true`.

## 11. Version 17: region star chests (#806)

Additive. Migration 16 to 17 adds `"region_chests": {}`.

| Key | Where | Type | Meaning |
| --- | --- | --- | --- |
| `region_chests` | top level | `{"<region id>": [<stars>, ...]}` | Star chests already opened, per region, by their star threshold. Thresholds are ints ≥ 1, each once. A missing region means nothing opened. |

**Rules (core).** A chest is ready when the stars won in its region reach its threshold and it is not opened yet, so
stars won before this version count. Thresholds and contents are data, never in the state.

**Validation.** An unknown region id or threshold is kept and ignored.

**API.** `get_region_chests()` returns a copy. One mutation pays the contents and records the threshold in one
change; it is refused once the threshold is recorded.

## 12. Version 18: Arena seasons paid (#558)

Additive. Migration 17 to 18 adds `"arena_seasons": {}`.

| Key | Where | Type | Meaning |
| --- | --- | --- | --- |
| `arena_seasons` | top level | `{"<YYYY-MM>": "<grade id>"}` | Ended Arena seasons whose reward was granted, with the final grade (C5 `season_results`). |

**Rules (core).** A season already recorded pays nothing: it is only acknowledged to the server (C5). The
last recorded grade is the past grade shown on the profile. The server keeps the rating; none of it is stored here.

**Validation.** Keys are `YYYY-MM`, values snake_case ids; an unknown grade id is kept and ignored.

**API.** `get_arena_seasons()` returns a copy. One mutation records the season, credits the Éclats de Brume and,
when the season gives a title, adds it, in one change; it is refused once the season is recorded.

## 13. Version 19: duos seen (#798)

Additive. Migration 18 to 19 adds `"duos_seen": []`.

| Key | Where | Type | Meaning |
| --- | --- | --- | --- |
| `duos_seen` | top level | array of link ids | Links whose duo has fought for the player's side at least once. |

**Rules (core).** After a fight, the links of the `duo` events (C1 §3.5) whose `actor` is on the `player` side
are added. Sorted as added, no duplicate. A link only met on the enemy side is not recorded.

**Validation.** Strings in snake_case, no duplicate; an unknown link id is kept and ignored.

**API.** `get_duos_seen()` returns a copy. `record_duos(ids, now)` adds the new ones and returns them, so the
screen can say "new duo". The Grimoire count is `duos_seen` against the links of the data ("2 / 8").

## 14. Version 20: friendship (#859)

Additive. Migration 19 to 20 adds `"friendship": {"points": {}, "day": "", "fight_points": {}, "petted": [], "pages_read": []}`:
every monster starts at 0 points and nothing else changes. Friendship never gives power: no combat input reads it.

| Key | Where | Type | Meaning |
| --- | --- | --- | --- |
| `friendship.points` | top level | `{"<monster_id>": <int>}` | Friendship points of an owned monster. A missing id means 0. Never goes down. |
| `friendship.day` | top level | `"<YYYY-MM-DD>"` or `""` | Game day of `fight_points` and `petted`; on any other day both count as empty. |
| `friendship.fight_points` | top level | `{"<monster_id>": <int>}` | Points won from fights on `day`, capped per monster. |
| `friendship.petted` | top level | array of monster ids | Monsters whose petting already gave its points on `day`. |
| `friendship.pages_read` | top level | array of monster ids | Monsters whose story page has been read. |

**Rules (core).**
- After a fight, each monster of the player's team that fought gets `fight_won` or `fight_lost` points
  (`friendship.csv`, C2 §8), in every fight mode. A sweep counts as one won fight per use, an auto run as the
  fights it stands for.
- Fight points of a monster stop at `daily_fight_cap` per game day; the last gain is cut to the cap.
- The first petting of a monster on a game day gives `petting` points, outside the cap. Later ones give 0.
- A duplicate, a level or an awakening changes nothing.
- Hearts: the number of `heart_<n>` thresholds reached by the points (0 to 5).
- A change that would move `day` backwards is applied to the stored day (the phone clock went back).

**Pace.** With the §8 values: heart 1 after 5 won fights (day one); a monster of the main team that reaches the
cap and is petted gains 110 points a day, so heart 3 on day 7 and heart 5 on day 28. At 8 won fights a day
and petting (90 points), heart 5 on day 34.

**Validation.** Points are ints ≥ 0, ids snake_case, no duplicate in the arrays; an unknown monster id is kept
and ignored.

**API.** `get_friendship()` returns a copy. Read side, in `Friendship` (core): `hearts(state, id)` (0 to 5),
`progress(state, id)` -> `{points, current, next}` (thresholds around the points; `next` is 0 at 5 hearts),
`opened(state, id)` (the `opens` ids reached), `has_new_page(state, id)` (page opened and not read). Changes:
`after_fight(state, team_ids, won, count, now)` and `pet(state, id, now)` return the hearts gained as
`[{monster_id, heart, opens}]`; `read_page(state, id, now)` records the page.

## 15. Version 21: story choices (#878)

Additive. Migration 20 to 21 adds `"story_choices": {}`.

| Field | Place | Value | Meaning |
|---|---|---|---|
| `story_choices` | top level | object, scene id (C2 §9) to `1` or `2` | The button picked in a scene with two, so that a later scene can react. |

**API.** `get_story_choice(scene_id)` returns `0` when none. `record_story_choice(scene_id, answer, now)`
keeps the first answer only: reading a scene again from the Book changes nothing. An answer other than
`1` or `2`, or an empty scene id, is refused. A choice never gives or costs anything.

## 16. Version 22: the last Guardians beaten (#871)

Additive. Migration 21 to 22 adds `"guardian_wins": {}`: a region already won stays without an entry.

| Field | Place | Value | Meaning |
|---|---|---|---|
| `guardian_wins` | top level | `{"<region_id>": {"day": "<YYYY-MM-DD>", "by": "<monster_id>"}}` | The first win over the region's last Guardian (its last campaign level): the game day and the player monster that gave the last blow. |

**Rules (core).** Written when a campaign fight wins a region's last level for the first time (no star before),
in the same change as the stars. `by` is the player monster named by the `by` of the last enemy `death` event
(C1 §3); `""` when that blow has no player unit (`by` is `null` or an enemy). Never written again, and a sweep
never writes it.

**Validation.** Region ids and `by` are snake_case (`by` may be `""`), `day` is a game day, no other key in an
entry; an unknown region or monster id is kept and ignored.

**API.** `get_guardian_win(region)` returns a copy, `{}` when unknown: the reader then hides the date and the
last blow. The mutation belongs to the campaign fight (`record_guardian_win(region, by, now)`, refused once
the region has an entry).

## 17. Version 23: the fishing log (#966)

Additive. Migration 22 to 23 adds `"fishing_log": {"xp": 0, "caught": {}}`; today's casts
(`side_games.fishing`) are kept.

| Field | Place | Value | Meaning |
|---|---|---|---|
| `fishing_log` | top level | `{"xp": <int>, "caught": {"<fish_id>": <int>}}` | All fishing experience ever gained, and how many of each fish were caught. Never reset. |

**Rules (core).** Written by a cast that catches, in the same change as its reward. The fishing level and the
rarity odds are recomputed from `xp` and `side_fishing*.csv`, never stored.

**Validation.** Exactly `xp` and `caught`; counts are ints ≥ 0; fish ids are snake_case, an unknown one is
kept and ignored.

**API.** `get_fishing_log()` returns a copy; `save_side_game(..., catch)` with `catch = {id, xp}` writes it.

## 18. Version 24: the awakened form (#889)

Additive. Migration 23 to 24 adds `"awakened_shown": true` to every owned monster.

| Key | Where | Type | Meaning |
| --- | --- | --- | --- |
| `awakened_shown` | `<owned monster>` | bool | The switch "Forme éveillée" of the sheet. A look only: no stat. It has an effect only at the last awakening star. |

**Rules (core).** A new monster has `true`, so the fifth star shows the form without any action. Turning it off
keeps it off. The key is stored at any number of stars.

**Validation.** A bool. The key may be missing and then reads as `true`.

**API.** `get_monster()` always returns the key. `set_awakened_shown(monster_id, shown, now) -> bool` writes it;
`false`, nothing changed, when the monster is not owned or is below the last awakening star. The rival of the
Arena has no switch: its form follows its stars (C5 unchanged).

## 19. Version 25: the duo of the day (#944)

Additive. Migration 24 to 25 adds `"duo_paid": ""` to `dailies`.

| Key | Where | Type | Meaning |
| --- | --- | --- | --- |
| `duo_paid` | `dailies` | string | The game day (`YYYY-MM-DD`) whose duo bonus was paid, `""` if none. |

**Rules (core).** The duo of a day is derived from the date, never stored. The bonus of game day `d` can be paid
while `duo_paid < d`. A new draw of the daily quests keeps `duo_paid`. An earlier clock pays nothing.

**Validation.** `""` or a day (§1). The key may be missing and then reads as `""`.

**API.** `get_dailies()` always returns the key. `pay_duo_bonus(day, rewards, now) -> bool` adds the amounts and
writes `day` in one change; `false`, nothing changed, when `day` is not after `duo_paid` or an amount is negative.

## 20. Version 26: outfits of the Conteur (#1015)

Additive. Migration 25 to 26 adds `"outfits": {"owned": ["night"], "worn": "night"}`.

| Key | Where | Type | Meaning |
| --- | --- | --- | --- |
| `outfits.owned` | top level | array of ids | Owned outfits (`outfits.csv`), each once. |
| `outfits.worn` | top level | id | The worn one. Looks only: no stat. |

**Rules (core).** `Outfits` buys (price and currency from data) and wears; nothing is ever removed. A worn id not
owned, or unknown to the data, reads as `night`. When two saves conflict, the outfits owned by either are kept.

**Validation.** Both keys present, ids in `snake_case`, no id twice.

**API.** `get_outfits()`, `get_outfit()`, `add_outfit(id, now) -> bool`, `set_outfit(id, now) -> bool` (owned only).

## 21. Version 27: the Veillée run (#1039)

Additive. Migration 26 to 27 adds `"vigil": {"paid_day": "", "run": {}}`.

| Key | Type | Meaning |
| --- | --- | --- |
| `vigil.paid_day` | day or `""` | Game day of the last finished run paid triple. |
| `vigil.run` | object | `{}` outside a run, else the run below, saved after each fight. |
| `run.seed`, `.level` | int | Seed of the run; average team level when it started. |
| `run.team` | array | The 5 units chosen at the start (`team` format). |
| `run.foes` | array of level ids | The campaign level whose enemy team each of the fights takes. |
| `run.fight` | int | Fights won. |
| `run.health` | monster id -> int | HP left, per mille of max HP (1 to 1000). |
| `run.powers` | power id -> 1 or 2 | Powers taken (`vigil_powers.csv`). |
| `run.offer` | array of power ids | Choice waiting; `[]` when the next step is a fight. |
| `run.gold`, `.souls`, `.fragments` | int, int, monster id -> int | Rewards of the fights won, already credited; used by the daily triple. |

**API.** `get_vigil() -> {paid_day, run}`, `set_vigil(vigil, now) -> bool` (used by `Vigil` only).
