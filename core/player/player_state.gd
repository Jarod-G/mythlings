class_name PlayerState
extends RefCounted
## The player's whole progress, per contract C3 (`docs/contracts/C3-player-state.md`).
##
## Read API: the `get_*` / `owns` methods and `to_dict()`. They always return copies, so a caller
## can never change the state through them. Mutations are core methods added by the stories that
## own each rule (economy, levels, captures…); each one ends with `_commit(now)`, which emits
## `changed` so the save (E4-1) and the screens can react.

## Emitted after every mutation.
signal changed

## Current version of the state shape. Bump it, with a migration, in a contract PR (C3 §4).
const VERSION := 27
## The outfit of the Conteur every player owns (C3 v26).
const BASE_OUTFIT := "night"

const CURRENCIES: Array[String] = ["gold", "scales", "mist_shards", "awakening_shards", "souls",
		"cloth", "mist_thread"]
const GEAR_SLOTS: Array[String] = ["hat", "robe", "cape", "boots", "grimoire"]
const GEAR_RARITIES: Array[String] = ["common", "rare", "epic", "legendary", "mythic"]
const GEAR_PLUS_MAX := 10
const ELEMENTS: Array[String] = ["flame", "tide", "sylve", "rock", "storm", "frost", "light", "mist"]
## Contract ranges (GDD §6), not balance values.
const LEVEL_MIN := 1
const LEVEL_MAX := 60
const STARS_MAX := 5
const LEVEL_STARS_MAX := 3
## Most exhausted monsters: 2 per Titan leaderboard.
const EXHAUSTED_MAX := 4
const RELIC_SLOTS := 2
const RELIC_PLUS_MAX := 10
const TALENT_TIERS := 3
const TEAM_SIZE_MAX := 5
const GRID_ROWS := 2
## The modes that keep their own saved team (C3 v12).
const TEAM_MODES: Array[String] = ["titan", "echo", "bridge"]
## The teams the player keeps to load from the placement (#747), and the length of their name.
const SAVED_TEAM_SLOTS := 3
const SAVED_TEAM_NAME_MAX := 16
## The side games of `side_games` (C3 §7).
const SIDE_GAMES: Array[String] = ["mine", "challenge", "fishing", "garden", "lost_echoes", "race"]
const GRID_COLS := 3
## Pre-combat orders, same sets as contract C1 §2.
const TARGET_ORDERS: Array[String] = ["closest", "weakest", "back_row", "support"]
const ULTIMATE_ORDERS: Array[String] = ["asap", "boss_below_50", "ally_below_30"]

var _data: Dictionary
var _batching := false
var _batch_changed := false
static var _gear_rules: StorytellerGear


func _init(data: Dictionary) -> void:
	_data = data


## A fresh state for a new player, with every balance at 0 (the GDD gives no starting resources).
static func new_game(now: int) -> PlayerState:
	var essences := {}
	for element in ELEMENTS:
		essences[element] = 0
	var currencies := {"essences": essences}
	for currency in CURRENCIES:
		currencies[currency] = 0
	return PlayerState.new({
		"version": VERSION,
		"created_at": now,
		"updated_at": now,
		"storyteller": {"rank": 1, "xp": 0, "appearance": StorytellerGear.BASE_LOOK,
				"equipped": _new_equipped()},
		"currencies": currencies,
		"fragments": {},
		"monsters": {},
		"thread_of_fate": {},
		"team": [],
		"dailies": {"day": "", "quests": [], "chest": false, "duo_paid": ""},
		"calendar": {"days": 0, "last_login_day": ""},
		"expeditions": {"last_collected_at": now},
		"campaign": _new_campaign(),
		"well": {"floor": 0},
		"echo": _new_echo(),
		"titan": _new_titan(),
		"titan_balanced": _new_titan(),
		"legends": _new_legends(),
		"profile_snapshot": _new_snapshot(),
		"shop": _new_shop(),
		"uniques": [],
		"titles": _new_titles(),
		"outfits": _new_outfits(),
		"vigil": _new_vigil(),
		"gear": [],
		"gear_collection": [],
		"arena_defense": [],
		"mode_teams": {},
		"side_games": {},
		"grimoire_rewards": {},
		"region_chests": {},
		"arena_seasons": {},
		"duos_seen": [],
		"friendship": _new_friendship(),
		"story_choices": {},
		"guardian_wins": {},
		"fishing_log": _new_fishing_log(),
		"saved_teams": _new_saved_teams(),
	})


## Migrates then validates `data` (for example parsed from the save). Returns null if invalid:
## call `validate(migrate(data))` to get the reasons.
static func from_dict(data: Dictionary) -> PlayerState:
	var migrated := migrate(data)
	if not validate(migrated).is_empty():
		return null
	return PlayerState.new(migrated)


## Brings `data` up to VERSION, one step at a time. JSON numbers that are whole become int.
## A version that is not an int, below 1 or above VERSION is left as is (validate() rejects it).
static func migrate(data: Dictionary) -> Dictionary:
	var migrated: Dictionary = _normalize(data.duplicate(true))
	var version: Variant = migrated.get("version")
	if not version is int or version < 1 or version > VERSION:
		return migrated
	while migrated["version"] < VERSION:
		migrated = _migrate_step(migrated)
	_drop_stale_mode_teams(migrated)
	_drop_stale_saved_teams(migrated)
	return migrated


## Every way `data` breaks contract C3. Empty means valid.
static func validate(data: Dictionary) -> PackedStringArray:
	var errors: PackedStringArray = []
	var version: Variant = data.get("version")
	if not version is int:
		errors.append("version must be an integer")
	elif version > VERSION:
		errors.append("version %d is newer than this game (%d): refused" % [version, VERSION])
	elif version != VERSION:
		errors.append("version %d is not migrated to %d" % [version, VERSION])
	_check_count(errors, "created_at", data.get("created_at"))
	_check_count(errors, "updated_at", data.get("updated_at"))
	if data.get("updated_at") is int and data.get("created_at") is int and data["updated_at"] < data["created_at"]:
		errors.append("updated_at is before created_at")

	var storyteller: Dictionary = _section(errors, data, "storyteller", TYPE_DICTIONARY)
	if not storyteller.is_empty():
		_check_range(errors, "storyteller.rank", storyteller.get("rank"), 1, -1)
		_check_count(errors, "storyteller.xp", storyteller.get("xp"))

	var currencies: Dictionary = _section(errors, data, "currencies", TYPE_DICTIONARY)
	if not currencies.is_empty():
		_check_keys(errors, "currencies", currencies, CURRENCIES + ["essences"])
		for currency in CURRENCIES:
			_check_count(errors, "currencies." + currency, currencies.get(currency))
		var essences: Variant = currencies.get("essences")
		if essences is Dictionary:
			_check_keys(errors, "currencies.essences", essences, ELEMENTS)
			for element in ELEMENTS:
				_check_count(errors, "currencies.essences." + element, essences.get(element))
		else:
			errors.append("currencies.essences must be an object")

	for section in ["fragments", "thread_of_fate"]:
		var counters: Dictionary = _section(errors, data, section, TYPE_DICTIONARY)
		for id: Variant in counters:
			_check_id(errors, section, id)
			_check_count(errors, "%s.%s" % [section, id], counters[id])

	var monsters: Dictionary = _section(errors, data, "monsters", TYPE_DICTIONARY)
	for id: Variant in monsters:
		_check_id(errors, "monsters", id)
		_check_monster(errors, "monsters.%s" % id, monsters[id])

	_check_team(errors, _section(errors, data, "team", TYPE_ARRAY), monsters)

	var dailies: Dictionary = _section(errors, data, "dailies", TYPE_DICTIONARY)
	if not dailies.is_empty():
		_check_day(errors, "dailies.day", dailies.get("day"))
		var quests: Variant = dailies.get("quests")
		if not quests is Array:
			errors.append("dailies.quests must be an array")
		else:
			for i in quests.size():
				var quest: Variant = quests[i]
				var where := "dailies.quests[%d]" % i
				if not quest is Dictionary:
					errors.append("%s must be an object" % where)
					continue
				_check_id(errors, where + ".id", quest.get("id"))
				_check_count(errors, where + ".progress", quest.get("progress"))
				if not quest.get("claimed") is bool:
					errors.append("%s.claimed must be a bool" % where)

		if not dailies.get("chest", false) is bool:
			errors.append("dailies.chest must be a bool")
		if dailies.get("duo_paid", "") != "":
			_check_day(errors, "dailies.duo_paid", dailies["duo_paid"])

	var calendar: Dictionary = _section(errors, data, "calendar", TYPE_DICTIONARY)
	if not calendar.is_empty():
		_check_count(errors, "calendar.days", calendar.get("days"))
		_check_day(errors, "calendar.last_login_day", calendar.get("last_login_day"))

	var expeditions: Dictionary = _section(errors, data, "expeditions", TYPE_DICTIONARY)
	if not expeditions.is_empty():
		_check_keys(errors, "expeditions", expeditions, ["last_collected_at"])
		_check_count(errors, "expeditions.last_collected_at", expeditions.get("last_collected_at"))

	# Checked even when empty: an empty object lacks the keys the read API needs.
	var campaign: Dictionary = _section(errors, data, "campaign", TYPE_DICTIONARY)
	if data.get("campaign") is Dictionary:
		_check_campaign(errors, campaign)
	var well: Dictionary = _section(errors, data, "well", TYPE_DICTIONARY)
	if data.get("well") is Dictionary:
		_check_keys(errors, "well", well, ["floor"])
		_check_count(errors, "well.floor", well.get("floor"))
	var echo: Dictionary = _section(errors, data, "echo", TYPE_DICTIONARY)
	if data.get("echo") is Dictionary:
		_check_attempts(errors, "echo", echo, _new_echo())
	for section: String in ["titan", "titan_balanced"]:
		var titan: Dictionary = _section(errors, data, section, TYPE_DICTIONARY)
		if data.get(section) is Dictionary:
			_check_attempts(errors, section, titan, _new_titan())
	var legends: Dictionary = _section(errors, data, "legends", TYPE_DICTIONARY)
	if data.get("legends") is Dictionary:
		_check_legends(errors, legends)
	var shop: Dictionary = _section(errors, data, "shop", TYPE_DICTIONARY)
	if data.get("shop") is Dictionary:
		_check_shop(errors, shop)
	_check_uniques(errors, data)
	_check_titles(errors, data)
	_check_outfits(errors, data)
	_check_vigil(errors, data)
	_check_gear(errors, data)
	var defense_errors := PackedStringArray()
	_check_team(defense_errors, _section(errors, data, "arena_defense", TYPE_ARRAY), monsters)
	for error in defense_errors:
		errors.append("arena_defense: " + error)
	_check_mode_teams(errors, _section(errors, data, "mode_teams", TYPE_DICTIONARY), monsters)
	_check_side_games(errors, _section(errors, data, "side_games", TYPE_DICTIONARY))
	_check_grimoire_rewards(errors, _section(errors, data, "grimoire_rewards", TYPE_DICTIONARY))
	_check_region_chests(errors, _section(errors, data, "region_chests", TYPE_DICTIONARY))
	_check_arena_seasons(errors, _section(errors, data, "arena_seasons", TYPE_DICTIONARY))
	_check_duos_seen(errors, _section(errors, data, "duos_seen", TYPE_ARRAY))
	var friendship: Dictionary = _section(errors, data, "friendship", TYPE_DICTIONARY)
	if data.get("friendship") is Dictionary:
		_check_friendship(errors, friendship)
	_check_saved_teams(errors, _section(errors, data, "saved_teams", TYPE_ARRAY), monsters)
	_check_story_choices(errors, _section(errors, data, "story_choices", TYPE_DICTIONARY))
	_check_guardian_wins(errors, _section(errors, data, "guardian_wins", TYPE_DICTIONARY))
	_check_fishing_log(errors, _section(errors, data, "fishing_log", TYPE_DICTIONARY))
	var snapshot: Dictionary = _section(errors, data, "profile_snapshot", TYPE_DICTIONARY)
	if data.get("profile_snapshot") is Dictionary:
		_check_snapshot(errors, snapshot)
	return errors


# --- read API ----------------------------------------------------------------

func get_version() -> int:
	return _data["version"]


func get_created_at() -> int:
	return _data["created_at"]


func get_updated_at() -> int:
	return _data["updated_at"]


func get_storyteller_rank() -> int:
	return _data["storyteller"]["rank"]


func get_storyteller_xp() -> int:
	return _data["storyteller"]["xp"]


## Balance of "gold", "scales", "mist_shards" or "awakening_shards" (0 for an unknown id).
func get_currency(currency: String) -> int:
	return _data["currencies"].get(currency, 0) if currency in CURRENCIES else 0


func get_essence(element: String) -> int:
	return _data["currencies"]["essences"].get(element, 0)


func get_fragments(monster_id: String) -> int:
	return _data["fragments"].get(monster_id, 0)


func owns(monster_id: String) -> bool:
	return _data["monsters"].has(monster_id)


## Owned monster ids, sorted.
func get_monster_ids() -> PackedStringArray:
	var ids := PackedStringArray(_data["monsters"].keys())
	ids.sort()
	return ids


## Copy of an owned monster ({level, stars, relics, talents, obtained_at, rare_colours,
## rare_shown, awakened_shown}), {} if not owned.
func get_monster(monster_id: String) -> Dictionary:
	if not owns(monster_id):
		return {}
	var monster: Dictionary = _data["monsters"][monster_id].duplicate(true)
	monster.merge({"rare_colours": false, "rare_shown": false, "awakened_shown": true})
	return monster


## Copy of the Grimoire reward steps claimed: region id -> percent steps.
func get_grimoire_rewards() -> Dictionary:
	return _data["grimoire_rewards"].duplicate(true)


## Records a region step of the Grimoire as claimed and pays it (#739; the rules belong to
## `GrimoireRewards`). False, with no change, when already claimed or a value is out of range.
func claim_grimoire_reward(region: String, percent: int, scales: int, shards: int,
		now: int) -> bool:
	var errors: PackedStringArray = []
	_check_id(errors, "region", region)
	var claimed: Array = _data["grimoire_rewards"].get(region, [])
	if not errors.is_empty() or percent < 1 or percent > 100 or scales < 0 or shards < 0 \
			or claimed.any(func(step: Variant) -> bool: return int(step) == percent):
		return false
	_data["grimoire_rewards"][region] = claimed + [percent]
	_data["currencies"]["scales"] += scales
	_data["currencies"]["awakening_shards"] += shards
	_commit(now)
	return true


## Copy of the star chests opened: region id -> star thresholds.
func get_region_chests() -> Dictionary:
	return _data["region_chests"].duplicate(true)


## Records a star chest of a region as opened and pays it (#806; the rules belong to
## `RegionChests`). False, with no change, when already opened or a value is out of range.
func open_region_chest(region: String, stars: int, scales: int, shards: int, cloth: int,
		now: int) -> bool:
	var errors: PackedStringArray = []
	_check_id(errors, "region", region)
	var opened: Array = _data["region_chests"].get(region, [])
	if not errors.is_empty() or stars < 1 or scales < 0 or shards < 0 or cloth < 0 \
			or opened.any(func(step: Variant) -> bool: return int(step) == stars):
		return false
	_data["region_chests"][region] = opened + [stars]
	_data["currencies"]["scales"] += scales
	_data["currencies"]["awakening_shards"] += shards
	_data["currencies"]["cloth"] += cloth
	_commit(now)
	return true


func get_thread_of_fate(monster_id: String) -> int:
	return _data["thread_of_fate"].get(monster_id, 0)


## Copy of the saved team: up to 5 {monster_id, row, col, orders?}, contract C1 unit format without level.
func get_team() -> Array:
	return _data["team"].duplicate(true)


func get_dailies() -> Dictionary:
	var dailies: Dictionary = _data["dailies"].duplicate(true)
	dailies["chest"] = dailies.get("chest", false)
	dailies["duo_paid"] = dailies.get("duo_paid", "")
	return dailies


func get_calendar() -> Dictionary:
	return _data["calendar"].duplicate(true)


## When the expedition gains were last collected (E4-6). Elapsed time = now minus this, clamped.
func get_expeditions_last_collected_at() -> int:
	return _data["expeditions"]["last_collected_at"]


## Best stars of a campaign level (E5-1), 0 if it was never won.
func get_level_stars(level_id: String) -> int:
	return _data["campaign"]["stars"].get(level_id, 0)


## Copy of the won campaign levels: level id -> best stars.
func get_campaign_stars() -> Dictionary:
	return _data["campaign"]["stars"].duplicate()


## Sweeps already used on the game day `day` ("YYYY-MM-DD"). The stored count belongs to one day.
func get_sweeps_used(day: String) -> int:
	var sweeps: Dictionary = _data["campaign"]["sweeps"]
	return sweeps["count"] if sweeps["day"] == day else 0


## Highest Well of Oblivion floor cleared (E5-3), 0 before the first one.
func get_well_floor() -> int:
	return _data["well"]["floor"]


## Echo attempts used and best score on the game day `day`; zeros on any other day.
func get_echo(day: String) -> Dictionary:
	var echo: Dictionary = _data["echo"]
	if echo["day"] != day:
		return {"attempts": 0, "best": 0}
	return {"attempts": echo["attempts"], "best": echo["best"]}


## The game day of the last Daily Echo attempt, "" before the first one.
func get_echo_day() -> String:
	return _data["echo"]["day"]


## Copy of the Titan progress, Free or Balanced: {week, attempts, best, stock, stock_day, tier,
## ranked_week} (E6-7).
func get_titan(balanced := false) -> Dictionary:
	return _data["titan_balanced" if balanced else "titan"].duplicate()


## What was bought in the catch-up shop during the ISO week `week` (E13-7): item id -> count; {} for
## any other week.
func get_shop_bought(week: String) -> Dictionary:
	return _data["shop"]["bought"].duplicate() if _data["shop"]["week"] == week else {}


func get_friendship() -> Dictionary:
	return _data["friendship"].duplicate(true)


## Stores the friendship computed by `Friendship` (C3 §14). Nothing changes on an invalid or equal
## one.
func save_friendship(friendship: Dictionary, now: int) -> bool:
	var errors: PackedStringArray = []
	_check_friendship(errors, friendship)
	if not errors.is_empty() or friendship == _data["friendship"]:
		return false
	_data["friendship"] = friendship.duplicate(true)
	_commit(now)
	return true


## The button picked in the scene `scene_id` (1 or 2), 0 when none.
func get_story_choice(scene_id: String) -> int:
	return _data["story_choices"].get(scene_id, 0)


## Keeps the first answer of a scene (C3 §15): reading it again changes nothing.
func record_story_choice(scene_id: String, answer: int, now: int) -> bool:
	if scene_id == "" or not answer in [1, 2] or _data["story_choices"].has(scene_id):
		return false
	_data["story_choices"][scene_id] = answer
	_commit(now)
	return true


## {"day", "by"} of the first win over the last Guardian of `region` (C3 §16), {} when unknown.
func get_guardian_win(region: String) -> Dictionary:
	return _data["guardian_wins"].get(region, {}).duplicate()


## Written by the campaign fight, once per region; `by` is "" when no player unit gave the blow.
func record_guardian_win(region: String, by: String, now: int) -> bool:
	var errors: PackedStringArray = []
	var win := {"day": GameDay.of(now), "by": by}
	_check_guardian_wins(errors, {region: win})
	if not errors.is_empty() or _data["guardian_wins"].has(region):
		return false
	_data["guardian_wins"][region] = win
	_commit(now)
	return true


func get_duos_seen() -> Array:
	return _data["duos_seen"].duplicate()


## Adds the links of `ids` not seen yet (C3 §13) and returns them.
func record_duos(ids: Array, now: int) -> Array:
	var added := []
	var errors: PackedStringArray = []
	for id: String in ids:
		_check_id(errors, "duos_seen", id)
		if errors.is_empty() and not id in _data["duos_seen"]:
			_data["duos_seen"].append(id)
			added.append(id)
	if not added.is_empty():
		_commit(now)
	return added


## Ended Arena seasons whose reward was paid: season ("YYYY-MM") -> final grade (C3 v18).
func get_arena_seasons() -> Dictionary:
	return _data["arena_seasons"].duplicate()


## Records the ended Arena season and pays it, `title` added when not "". False, with no change,
## when already recorded or a value is out of range.
func record_arena_season(season: String, grade: String, shards: int, title: String,
		now: int) -> bool:
	var errors: PackedStringArray = []
	_check_id(errors, "grade", grade)
	if title != "":
		_check_id(errors, "title", title)
	if not errors.is_empty() or not _is_month(season) or shards < 0 \
			or _data["arena_seasons"].has(season):
		return false
	_data["arena_seasons"][season] = grade
	_data["currencies"]["mist_shards"] += shards
	if title != "" and not owns_title(title):
		_data["titles"]["owned"].append(title)
	_commit(now)
	return true


## Copy of the owned unique relic ids (E13-8).
func get_uniques() -> Array:
	return _data["uniques"].duplicate()


## Version 10: {owned (title ids), worn (an owned id, or "")}.
func get_titles() -> Dictionary:
	return _data["titles"].duplicate(true)


func owns_title(id: String) -> bool:
	return id in _data["titles"]["owned"]


## Adds a title to the owned ones. False, with no change, for an invalid or owned id.
func add_title(id: String, now: int) -> bool:
	var errors: PackedStringArray = []
	_check_id(errors, "title", id)
	if not errors.is_empty() or owns_title(id):
		return false
	_data["titles"]["owned"].append(id)
	_commit(now)
	return true


## Wears the owned title `id`, or none with "". False, with no change, for a title not owned.
func wear_title(id: String, now: int) -> bool:
	if id != "" and not owns_title(id):
		return false
	if _data["titles"]["worn"] != id:
		_data["titles"]["worn"] = id
		_commit(now)
	return true


## Copy of the legend fatigue (E6-8): {fatigue_week, exhausted (monster ids), first_top_100_week}.
func get_legends() -> Dictionary:
	return _data["legends"].duplicate(true)


## Copy of the team shown on the profile: {taken_at (0 = never), team (monster ids), power}.
func get_profile_snapshot() -> Dictionary:
	return _data["profile_snapshot"].duplicate(true)


## Copy of the whole state, in the save format (C3 §5).
func to_dict() -> Dictionary:
	return _data.duplicate(true)


## Copy of the worn items: slot -> item key ("model:rarity:plus") or null.
func get_equipped() -> Dictionary:
	return _data["storyteller"]["equipped"].duplicate()


func get_appearance() -> String:
	return _data["storyteller"]["appearance"]


## Copy of the gear stacks: {model, rarity, plus, count}.
func get_gear() -> Array:
	return _data["gear"].duplicate(true)


func get_gear_count(model: String, rarity: String, plus: int) -> int:
	var at := _gear_index(model, rarity, plus)
	return 0 if at < 0 else _data["gear"][at]["count"]


## The count of the stack without the worn unit.
func get_gear_available(model: String, rarity: String, plus: int) -> int:
	var worn: bool = gear_key(model, rarity, plus) in _data["storyteller"]["equipped"].values()
	return maxi(get_gear_count(model, rarity, plus) - int(worn), 0)


func get_gear_collection() -> Array:
	return _data["gear_collection"].duplicate()


func get_arena_defense() -> Array:
	return _data["arena_defense"].duplicate(true)


## What the worn gear gives the fight team (C1 v6), {} when nothing is worn. `rules` defaults to
## the data of the game.
func get_storyteller_bonus(rules: StorytellerGear = null) -> Dictionary:
	if rules == null:
		if _gear_rules == null:
			_gear_rules = StorytellerGear.load_from(DataLoader.new())
		rules = _gear_rules
	return rules.bonus(get_equipped())


static func gear_key(model: String, rarity: String, plus: int) -> String:
	return "%s:%s:%d" % [model, rarity, plus]


# --- mutations ---------------------------------------------------------------

## Adds `delta` items to a stack (StorytellerGear decides when). False, with no change, when nothing
## changes or the stack would hold less than the worn unit.
func change_gear(model: String, rarity: String, plus: int, delta: int, now: int) -> bool:
	if not _is_snake_case(model) or not rarity in GEAR_RARITIES or plus < 0 or plus > GEAR_PLUS_MAX:
		return false
	var count := get_gear_count(model, rarity, plus) + delta
	var worn := get_gear_count(model, rarity, plus) - get_gear_available(model, rarity, plus)
	if delta == 0 or count < worn:
		return false
	var at := _gear_index(model, rarity, plus)
	if at < 0:
		_data["gear"].append({"model": model, "rarity": rarity, "plus": plus, "count": count})
	elif count == 0:
		_data["gear"].remove_at(at)
	else:
		_data["gear"][at]["count"] = count
	_commit(now)
	return true


## Wears `key` in `slot`, or nothing with "". StorytellerGear checks that the model fits the slot.
func set_equipped(slot: String, key: String, now: int) -> bool:
	if not slot in GEAR_SLOTS:
		return false
	if key != "":
		var parts := key.split(":")
		if parts.size() != 3 or get_gear_count(parts[0], parts[1], int(parts[2])) == 0:
			return false
	_data["storyteller"]["equipped"][slot] = key
	if key == "":
		_data["storyteller"]["equipped"][slot] = null
	_commit(now)
	return true


## False when the "model:rarity" pair was already made once.
func record_gear_collection(pair: String, now: int) -> bool:
	if pair in _data["gear_collection"]:
		return false
	_data["gear_collection"].append(pair)
	_commit(now)
	return true


func set_appearance(look: String, now: int) -> bool:
	if not _is_snake_case(look):
		return false
	_data["storyteller"]["appearance"] = look
	_commit(now)
	return true


## Copy of the owned outfit ids (C3 v26).
func get_outfits() -> Array:
	return _data["outfits"]["owned"].duplicate()


## The worn outfit, the base one when the saved id is not owned. `Outfits.worn` also drops an id
## unknown to the data.
func get_outfit() -> String:
	var id: String = _data["outfits"]["worn"]
	return id if id in _data["outfits"]["owned"] else BASE_OUTFIT


## False, with no change, for an invalid or owned id. The price is paid by the caller in the same
## `batch` (Outfits).
func add_outfit(id: String, now: int) -> bool:
	if not _is_snake_case(id) or id in _data["outfits"]["owned"]:
		return false
	_data["outfits"]["owned"].append(id)
	_commit(now)
	return true


## Wears an owned outfit, false otherwise.
func set_outfit(id: String, now: int) -> bool:
	if not id in _data["outfits"]["owned"]:
		return false
	_data["outfits"]["worn"] = id
	_commit(now)
	return true


## Like set_team, for the Arena defense.
func set_arena_defense(team: Array, now: int) -> PackedStringArray:
	var candidate: Array = _normalize(team.duplicate(true))
	var errors: PackedStringArray = []
	_check_team(errors, candidate, _data["monsters"])
	if errors.is_empty():
		_data["arena_defense"] = candidate
		_commit(now)
	return errors


## Replaces the saved team (placement screen). Returns the violations; the team is only changed
## when the list is empty.
func set_team(team: Array, now: int) -> PackedStringArray:
	var candidate: Array = _normalize(team.duplicate(true))
	var errors: PackedStringArray = []
	_check_team(errors, candidate, _data["monsters"])
	if errors.is_empty():
		_data["team"] = candidate
		_commit(now)
	return errors


## The team saved for `mode` (one of TEAM_MODES), empty if none.
func get_mode_team(mode: String) -> Array:
	return _data["mode_teams"].get(mode, []).duplicate(true)


## Like set_team, for the team of one mode, never touching the main one; an empty team forgets it.
func set_mode_team(mode: String, team: Array, now: int) -> PackedStringArray:
	var candidate: Array = _normalize(team.duplicate(true))
	var errors: PackedStringArray = []
	if not mode in TEAM_MODES:
		errors.append("unknown team mode %s" % mode)
	_check_team(errors, candidate, _data["monsters"])
	if errors.is_empty():
		if candidate.is_empty():
			_data["mode_teams"].erase(mode)
		else:
			_data["mode_teams"][mode] = candidate
		_commit(now)
	return errors


## The SAVED_TEAM_SLOTS slots, each null or {name, units} (a copy).
func get_saved_teams() -> Array:
	return _data["saved_teams"].duplicate(true)


## Saves `team` under `team_name` (trimmed) in `slot`, from 0; an empty team frees the slot. Returns
## the violations; nothing changes unless the list is empty.
func set_saved_team(slot: int, team_name: String, team: Array, now: int) -> PackedStringArray:
	var errors: PackedStringArray = []
	if slot < 0 or slot >= SAVED_TEAM_SLOTS:
		errors.append("no saved team slot %d" % slot)
		return errors
	var candidate: Variant = null
	if not team.is_empty():
		candidate = {"name": team_name.strip_edges(), "units": _normalize(team.duplicate(true))}
		_check_saved_team(errors, candidate, _data["monsters"])
	if errors.is_empty():
		_data["saved_teams"][slot] = candidate
		_commit(now)
	return errors


## The stored entry of a side game of SIDE_GAMES (a copy), {} if none. Its period is the game's rule.
func get_side_game(game_id: String) -> Dictionary:
	return _data["side_games"].get(game_id, {}).duplicate(true)


## The Book pages found by the side games, each once.
func get_book_pages() -> Array:
	return _data["side_games"].get("pages", []).duplicate()


## Fishing experience and how many of each fish were caught (C3 §17): {xp, caught} (a copy).
func get_fishing_log() -> Dictionary:
	return _data["fishing_log"].duplicate(true)


## One action of a side game (E17): stores `entry`, credits `rewards` (currency -> amount), adds
## the new `pages` and, for a fishing `catch` ({id, xp}), writes it in the log, in one change. Returns the reasons it was refused; nothing changes unless the
## list is empty. Called by the game's core only, which owns the rule.
func save_side_game(game_id: String, entry: Dictionary, rewards: Dictionary, pages: Array,
		now: int, catch := {}) -> PackedStringArray:
	var errors: PackedStringArray = []
	var log: Dictionary = _data["fishing_log"].duplicate(true)
	if not catch.is_empty():
		log["xp"] += catch["xp"]
		log["caught"][catch["id"]] = log["caught"].get(catch["id"], 0) + 1
		_check_fishing_log(errors, log)
	if not game_id in SIDE_GAMES:
		errors.append("unknown side game %s" % game_id)
	for currency: String in rewards:
		var amount: int = rewards[currency]
		if not currency in CURRENCIES or amount < 0:
			errors.append("bad reward %s %d" % [currency, amount])
	var games: Dictionary = _data["side_games"].duplicate(true)
	games[game_id] = _normalize(entry.duplicate(true))
	var found: Array = games.get("pages", [])
	for page: Variant in pages:
		if not page in found:
			found.append(page)
	if not found.is_empty():
		games["pages"] = found
	_check_side_games(errors, games)
	if not errors.is_empty():
		return errors
	_data["side_games"] = games
	_data["fishing_log"] = log
	for currency: String in rewards:
		_data["currencies"][currency] += rewards[currency]
	_commit(now)
	return errors


## Credits "gold", "scales", "mist_shards" or "awakening_shards" (E4-5). Like every credit and spend
## below, returns false, with no change, for an unknown id or an amount <= 0.
func add_currency(currency: String, amount: int, now: int) -> bool:
	if not currency in CURRENCIES:
		return false
	return _credit(_data["currencies"], currency, amount, now)


## Also false when the balance is lower than `amount`: a balance is never negative.
func spend_currency(currency: String, amount: int, now: int) -> bool:
	if not currency in CURRENCIES:
		return false
	return _debit(_data["currencies"], currency, amount, now)


func add_essence(element: String, amount: int, now: int) -> bool:
	if not element in ELEMENTS:
		return false
	return _credit(_data["currencies"]["essences"], element, amount, now)


func spend_essence(element: String, amount: int, now: int) -> bool:
	if not element in ELEMENTS:
		return false
	return _debit(_data["currencies"]["essences"], element, amount, now)


## Fragments of a monster, owned or not.
func add_fragments(monster_id: String, amount: int, now: int) -> bool:
	if not _is_snake_case(monster_id):
		return false
	return _credit(_data["fragments"], monster_id, amount, now)


func spend_fragments(monster_id: String, amount: int, now: int) -> bool:
	if not _is_snake_case(monster_id):
		return false
	return _debit(_data["fragments"], monster_id, amount, now)


## Marks the expedition gains as collected at `now` (E4-6). Never moves backwards, so a clock set
## back gives no elapsed time and the same hours can never be collected twice.
func mark_expeditions_collected(now: int) -> void:
	_data["expeditions"]["last_collected_at"] = maxi(_data["expeditions"]["last_collected_at"], now)
	_commit(now)


## Adds `amount` Souls (the shared level currency, E4-10) from expeditions (E4-6). Returns false,
## with no change, for an amount <= 0.
func add_souls(amount: int, now: int) -> bool:
	if amount <= 0:
		return false
	_data["currencies"]["souls"] += amount
	_commit(now)
	return true


## The Souls of a won fight: the pool gets `amount` and the Storyteller gets the same amount in XP
## (E4-11). Returns the reasons it was refused; nothing changes unless the list is empty.
func grant_win_souls(amount: int, leveling: Leveling, now: int) -> PackedStringArray:
	if amount <= 0:
		return PackedStringArray(["cannot give %d souls" % amount])
	_data["currencies"]["souls"] += amount
	_gain_storyteller_xp(amount, leveling)
	_commit(now)
	return PackedStringArray()


## Raises an owned monster by one level, paying the Souls and gold of `leveling` (E4-2). `server_cap`
## is the weekly cap (0 while unknown); the Titans beaten may raise it (`Leveling.cap_for`) and the
## Storyteller Rank may cap lower (`Leveling.max_level`).
## Returns the reasons it was refused; nothing changes unless the list is empty.
func level_up(monster_id: String, leveling: Leveling, server_cap: int, now: int) -> PackedStringArray:
	var errors := _pay_level(monster_id, leveling, server_cap)
	if errors.is_empty():
		_commit(now)
	return errors


## One level up for each id of `monster_ids`, in order, in one save (#898): all of them or none.
func level_up_many(monster_ids: Array, leveling: Leveling, server_cap: int,
		now: int) -> PackedStringArray:
	if monster_ids.is_empty():
		return PackedStringArray(["no level to pay"])
	var before: Dictionary = _data.duplicate(true)
	for id: String in monster_ids:
		var errors := _pay_level(id, leveling, server_cap)
		if not errors.is_empty():
			_data = before
			return errors
	_commit(now)
	return PackedStringArray()


## The level up itself, without the save.
func _pay_level(monster_id: String, leveling: Leveling, server_cap: int) -> PackedStringArray:
	if not owns(monster_id):
		return PackedStringArray(["unknown monster \"%s\"" % monster_id])
	var monster: Dictionary = _data["monsters"][monster_id]
	var level: int = monster["level"]
	var weekly_cap := leveling.cap_for(self, server_cap)
	var cap := leveling.max_level(weekly_cap, get_storyteller_rank())
	if level >= cap:
		return PackedStringArray(["level %d is at the level cap %d" % [level, cap]])
	var errors: PackedStringArray = []
	var souls_cost := leveling.souls_to_next(level, weekly_cap)
	var gold_cost := leveling.gold_to_next(level, weekly_cap)
	if _data["currencies"]["souls"] < souls_cost:
		errors.append("not enough souls: %d of %d" % [_data["currencies"]["souls"], souls_cost])
	if _data["currencies"]["gold"] < gold_cost:
		errors.append("not enough gold: %d of %d" % [_data["currencies"]["gold"], gold_cost])
	if not errors.is_empty():
		return errors
	_data["currencies"]["souls"] -= souls_cost
	monster["level"] = level + 1
	_data["currencies"]["gold"] -= gold_cost
	return errors


## Adds Storyteller XP (quest rewards, E5-5) and raises the rank as many times as it allows; the
## rest carries over. Returns the number of ranks gained (0, with no change, when amount <= 0).
func add_storyteller_xp(amount: int, leveling: Leveling, now: int) -> int:
	if amount <= 0:
		return 0
	var gained := _gain_storyteller_xp(amount, leveling)
	_commit(now)
	return gained


## Adds one star to an owned monster, paying its fragments (awakening shards replace missing ones,
## E13-9) and essences of its element (E4-4).
## Returns the reasons it was refused; nothing changes unless the list is empty.
func awaken(monster: MonsterDef, upgrades: Upgrades, now: int) -> PackedStringArray:
	if not owns(monster.id):
		return PackedStringArray(["unknown monster \"%s\"" % monster.id])
	var stars: int = _data["monsters"][monster.id]["stars"]
	if stars >= STARS_MAX:
		return PackedStringArray(["already at %d stars" % STARS_MAX])
	var cost := upgrades.awakening_cost(stars + 1)
	var errors: PackedStringArray = []
	var payment := upgrades.fragment_payment(stars + 1, get_fragments(monster.id))
	if not payment["covered"] or get_currency("awakening_shards") < payment["shards"]:
		errors.append("not enough fragments: %d of %d" % [get_fragments(monster.id), cost["fragments"]])
	if get_essence(monster.element) < cost["essences"]:
		errors.append("not enough essences: %d of %d" % [get_essence(monster.element), cost["essences"]])
	if not errors.is_empty():
		return errors
	_data["fragments"][monster.id] = get_fragments(monster.id) - payment["fragments"]
	_data["currencies"]["awakening_shards"] -= payment["shards"]
	_data["currencies"]["essences"][monster.element] -= cost["essences"]
	_data["monsters"][monster.id]["stars"] = stars + 1
	_commit(now)
	return errors


## Forges a +0 relic of `stat` in an empty `slot` of an owned monster, paying gold (E4-4). Returns
## the reasons it was refused; nothing changes unless the list is empty.
func forge_relic(monster_id: String, slot: int, stat: String, upgrades: Upgrades,
		now: int) -> PackedStringArray:
	var errors := _check_slot(monster_id, slot)
	if not errors.is_empty():
		return errors
	if not stat in Upgrades.RELIC_STATS:
		return PackedStringArray(["unknown relic stat \"%s\"" % stat])
	if _data["monsters"][monster_id]["relics"][slot] != null:
		return PackedStringArray(["slot %d already holds a relic" % slot])
	return _buy_relic(monster_id, slot, {"stat": stat, "plus": 0}, upgrades.forge_gold(), now)


## Raises the relic in `slot` by one, paying gold (E4-4). Returns the reasons it was refused;
## nothing changes unless the list is empty.
func upgrade_relic(monster_id: String, slot: int, upgrades: Upgrades, now: int) -> PackedStringArray:
	var errors := _check_slot(monster_id, slot)
	if not errors.is_empty():
		return errors
	var relic: Variant = _data["monsters"][monster_id]["relics"][slot]
	if relic == null:
		return PackedStringArray(["slot %d is empty" % slot])
	if relic.has("unique"):
		return PackedStringArray(["a unique relic has no level"])
	if relic["plus"] >= RELIC_PLUS_MAX:
		return PackedStringArray(["already at +%d" % RELIC_PLUS_MAX])
	var upgraded := {"stat": relic["stat"], "plus": relic["plus"] + 1}
	return _buy_relic(monster_id, slot, upgraded, upgrades.upgrade_gold(relic["plus"]), now)


## Changes the stat of the relic in `slot`, keeping its level, for the forge price and with no
## refund (E4-8). Returns the reasons it was refused; nothing changes unless the list is empty.
func reforge_relic(monster_id: String, slot: int, stat: String, upgrades: Upgrades,
		now: int) -> PackedStringArray:
	var errors := _check_slot(monster_id, slot)
	if not errors.is_empty():
		return errors
	if not stat in Upgrades.RELIC_STATS:
		return PackedStringArray(["unknown relic stat \"%s\"" % stat])
	var relic: Variant = _data["monsters"][monster_id]["relics"][slot]
	if relic == null:
		return PackedStringArray(["slot %d is empty" % slot])
	if relic.has("unique"):
		return PackedStringArray(["a unique relic cannot be reforged"])
	if relic["stat"] == stat:
		return PackedStringArray(["the relic already raises %s" % stat])
	var reforged := {"stat": stat, "plus": relic["plus"]}
	return _buy_relic(monster_id, slot, reforged, upgrades.forge_gold(), now)


## Picks `talent_id` at `tier` (1 to 3) for an owned monster, paying the tier's essences of its
## element (E4-7). It replaces the tier's previous choice, at the same price. Returns the reasons it
## was refused; nothing changes unless the list is empty.
func choose_talent(monster: MonsterDef, tier: int, talent_id: String, talents: Talents,
		now: int) -> PackedStringArray:
	if not owns(monster.id):
		return PackedStringArray(["unknown monster \"%s\"" % monster.id])
	if not talent_id in talents.options(monster.role, tier):
		return PackedStringArray(["\"%s\" is not a tier %d talent of a %s" % [talent_id, tier, monster.role]])
	var owned: Dictionary = _data["monsters"][monster.id]
	if owned["talents"][tier - 1] == talent_id:
		return PackedStringArray(["\"%s\" is already chosen" % talent_id])
	var cost := talents.tier_cost(tier)
	var errors: PackedStringArray = []
	if owned["level"] < cost["min_level"]:
		errors.append("tier %d unlocks at level %d" % [tier, cost["min_level"]])
	if get_essence(monster.element) < cost["essences"]:
		errors.append("not enough essences: %d of %d" % [get_essence(monster.element), cost["essences"]])
	if not errors.is_empty():
		return errors
	_data["currencies"]["essences"][monster.element] -= cost["essences"]
	owned["talents"][tier - 1] = talent_id
	_commit(now)
	return errors


## The capture roll of one win against `monster` (E4-3). The Thread of Fate counts the win, and the
## capture is sure when it reaches the rarity's threshold; any capture resets it. A new monster
## starts at level 1, a duplicate gives fragments. Returns {monster_id, captured, guaranteed, new,
## fragments, thread, rare_unlocked}, or {} with no change when this win cannot capture it (an enemy without a
## rarity, a legendary outside a Guardian). A capture can also unlock the rare colours and show
## them at once; that roll has its own seed and leaves `rng` untouched.
func roll_capture(monster: MonsterDef, rules: CaptureRules, on_guardian: bool, rng: Rng,
		now: int) -> Dictionary:
	if not rules.can_drop(monster.rarity, on_guardian):
		return {}
	var thread := get_thread_of_fate(monster.id) + 1
	var guaranteed := thread >= rules.guaranteed_at(monster.rarity)
	var captured := guaranteed or rng.chance(rules.chance(monster.rarity))
	var result := {"monster_id": monster.id, "captured": captured, "guaranteed": guaranteed,
			"new": false, "fragments": 0, "thread": 0 if captured else thread, "rare_unlocked": false}
	_data["thread_of_fate"][monster.id] = result["thread"]
	if captured:
		if owns(monster.id):
			result["fragments"] = rules.duplicate_fragments(monster.rarity)
			_data["fragments"][monster.id] = get_fragments(monster.id) + result["fragments"]
		else:
			result["new"] = true
			_data["monsters"][monster.id] = _new_monster(now)
		result["rare_unlocked"] = _roll_rare_colours(monster, rules, rng, now)
	_commit(now)
	return result


## Shows the rare colours of an owned monster, or its usual ones. False, with no change, when the
## monster is not owned or `shown` asks for colours not unlocked.
func set_rare_shown(monster_id: String, shown: bool, now: int) -> bool:
	var monster := get_monster(monster_id)
	if monster.is_empty() or (shown and not monster["rare_colours"]):
		return false
	_data["monsters"][monster_id]["rare_colours"] = monster["rare_colours"]
	_data["monsters"][monster_id]["rare_shown"] = shown
	_commit(now)
	return true


## The switch of the awakened form (C3 §18), a look only. False, with no change, when the monster
## is not owned or is below the last awakening star.
func set_awakened_shown(monster_id: String, shown: bool, now: int) -> bool:
	var monster := get_monster(monster_id)
	if monster.is_empty() or monster["stars"] < STARS_MAX:
		return false
	_data["monsters"][monster_id]["awakened_shown"] = shown
	_commit(now)
	return true


## True when this capture unlocks the rare colours of an owned monster.
func _roll_rare_colours(monster: MonsterDef, rules: CaptureRules, rng: Rng, now: int) -> bool:
	if get_monster(monster.id)["rare_colours"]:
		return false
	var own := Rng.new(hash("rare|%d|%s|%d" % [rng.get_state(), monster.id, get_fragments(monster.id)]))
	if not own.chance(rules.rare_chance_of(monster.id, monster.rarity, now)):
		return false
	_data["monsters"][monster.id]["rare_colours"] = true
	_data["monsters"][monster.id]["rare_shown"] = true
	return true


## Keeps the best stars (1 to 3) of a won campaign level (E5-1). False, with no change, for a bad
## id or star count.
func record_level_stars(level_id: String, stars: int, now: int) -> bool:
	if not _is_snake_case(level_id) or stars < 1 or stars > LEVEL_STARS_MAX:
		return false
	_data["campaign"]["stars"][level_id] = maxi(stars, get_level_stars(level_id))
	_commit(now)
	return true


## Counts one sweep on the game day `day` (E5-1); the daily limit belongs to `Campaign`. False, with
## no change, when `day` is not a game day.
func count_sweep(day: String, now: int) -> bool:
	if not is_day(day):
		return false
	_data["campaign"]["sweeps"] = {"day": day, "count": get_sweeps_used(day) + 1}
	_commit(now)
	return true


## Runs several mutations as one change: `changed` is emitted once, after `changes`, if any of them
## committed, so the save never writes half of an outcome. A batch inside a batch joins it.
func batch(changes: Callable) -> void:
	if _batching:
		changes.call()
		return
	_batching = true
	_batch_changed = false
	changes.call()
	_batching = false
	if _batch_changed:
		changed.emit()


## Records the win of the next Well floor (E5-3) and credits its reward, in one change. False, with
## no change, when `floor_number` is not the next one or a reward is negative.
func clear_well_floor(floor_number: int, gold: int, mist_shards: int, now: int,
		mist_thread := 0) -> bool:
	if floor_number != get_well_floor() + 1 or gold < 0 or mist_shards < 0 or mist_thread < 0:
		return false
	_data["well"]["floor"] = floor_number
	_data["currencies"]["gold"] += gold
	_data["currencies"]["mist_shards"] += mist_shards
	_data["currencies"]["mist_thread"] += mist_thread
	_commit(now)
	return true


## Gives a player who owns no monster the units of `team` (C3 team format) at level 1, as the saved
## team (E5-7). False, with no change, when a monster is already owned or the team is invalid.
func grant_starter_team(team: Array, now: int) -> bool:
	if team.is_empty() or not _data["monsters"].is_empty():
		return false
	var monsters := {}
	for unit: Dictionary in team:
		monsters[unit.get("monster_id", "")] = _new_monster(now)
	var errors: PackedStringArray = []
	_check_team(errors, team, monsters)
	if not errors.is_empty():
		return false
	_data["monsters"] = monsters
	_data["team"] = team.duplicate(true)
	_commit(now)
	return true


## Counts one Daily Echo attempt on the game day `day`, keeps the best score and credits the
## essences, in one change (E6-6; the daily limit belongs to `Echo`). False, with no change, for an
## invalid day or element or a negative value.
func record_echo_attempt(day: String, score: int, element: String, essences: int, now: int,
		mist_thread := 0) -> bool:
	if not is_day(day) or not element in ELEMENTS or score < 0 or essences < 0 or mist_thread < 0:
		return false
	var used := get_echo(day)
	_data["echo"] = {"day": day, "attempts": used["attempts"] + 1,
			"best": maxi(used["best"], score)}
	_data["currencies"]["essences"][element] += essences
	_data["currencies"]["mist_thread"] += mist_thread
	_commit(now)
	return true


## Replaces the quests with the ones drawn for the game day `day` (E5-5). False, with no change,
## unless `day` is later than the drawn day and the ids are valid.
func set_daily_quests(day: String, quest_ids: PackedStringArray, now: int) -> bool:
	if not is_day(day) or day <= _data["dailies"]["day"]:
		return false
	var quests := []
	for id in quest_ids:
		if not _is_snake_case(id):
			return false
		quests.append({"id": id, "progress": 0, "claimed": false})
	_data["dailies"] = {"day": day, "quests": quests, "chest": false,
			"duo_paid": _data["dailies"].get("duo_paid", "")}
	_commit(now)
	return true


## Pays the chest of the drawn day and marks it paid, in one change (#779; the contents belong to
## `Dailies`). False, with no change, while a quest of the day is unclaimed, once it is paid or for
## a negative amount.
func pay_quest_chest(scales: int, shards: int, cloth: int, now: int) -> bool:
	var dailies: Dictionary = _data["dailies"]
	var quests: Array = dailies["quests"]
	if dailies.get("chest", false) or quests.is_empty() or scales < 0 or shards < 0 or cloth < 0 \
			or quests.any(func(quest: Dictionary) -> bool: return not quest["claimed"]):
		return false
	dailies["chest"] = true
	_data["currencies"]["scales"] += scales
	_data["currencies"]["awakening_shards"] += shards
	_data["currencies"]["cloth"] += cloth
	_commit(now)
	return true


## Adds progress to a quest of the day, up to `goal`. False, with no change, for a quest that is
## not drawn or nothing to add.
func add_quest_progress(quest_id: String, amount: int, goal: int, now: int) -> bool:
	var quest := _quest(quest_id)
	if quest.is_empty() or amount <= 0 or quest["progress"] >= goal:
		return false
	quest["progress"] = mini(quest["progress"] + amount, goal)
	_commit(now)
	return true


## Marks a finished quest claimed and pays it (scales, awakening shards, Storyteller XP). False,
## with no change, when it is not drawn, not finished, already claimed or a reward is negative.
func claim_quest(quest_id: String, goal: int, scales: int, shards: int, xp: int,
		leveling: Leveling, now: int, cloth := 0) -> bool:
	var quest := _quest(quest_id)
	if quest.is_empty() or quest["claimed"] or quest["progress"] < goal \
			or scales < 0 or shards < 0 or xp < 0 or cloth < 0:
		return false
	quest["claimed"] = true
	_data["currencies"]["scales"] += scales
	_data["currencies"]["awakening_shards"] += shards
	_data["currencies"]["cloth"] += cloth
	_gain_storyteller_xp(xp, leveling)
	_commit(now)
	return true


## Counts one Titan attempt of the ISO week `week` made on the game day `day`, keeps the best score
## of the week and the attempts left in stock, in one change (E6-7; the rules belong to `Titan`).
## False, with no change, for an invalid week or day, a day before the last attempt or a negative
## value.
func record_titan_attempt(week: String, day: String, score: int, stock: int, now: int,
		balanced := false) -> bool:
	var errors: PackedStringArray = []
	_check_week(errors, "week", week)
	var section := "titan_balanced" if balanced else "titan"
	var titan: Dictionary = _data[section]
	if week == "" or not errors.is_empty() or not is_day(day) or day < titan["stock_day"] \
			or score < 0 or stock < 0:
		return false
	var same: bool = titan["week"] == week
	_data[section] = {"week": week, "attempts": (titan["attempts"] if same else 0) + 1,
			"tier": titan["tier"] if same else 0, "ranked_week": titan["ranked_week"],
			"best": maxi(titan["best"] if same else 0, score), "stock": stock, "stock_day": day}
	_commit(now)
	return true


## Pays the damage reward tiers of the week (E6-7): `tier` is how many are paid after this. False,
## with no change, unless it raises the paid count and the rewards are not negative.
func claim_titan_tiers(tier: int, scales: int, shards: int, now: int, balanced := false) -> bool:
	var titan: Dictionary = _data["titan_balanced" if balanced else "titan"]
	if tier <= titan["tier"] or scales < 0 or shards < 0:
		return false
	titan["tier"] = tier
	_data["currencies"]["scales"] += scales
	_data["currencies"]["mist_shards"] += shards
	_commit(now)
	return true


## Pays the rank reward of the finished ISO week `week` (E6-7). False, with no change, unless the
## week is later than the last one paid and the rewards are not negative.
func claim_titan_rank(week: String, scales: int, shards: int, now: int, balanced := false,
		mist_thread := 0) -> bool:
	var errors: PackedStringArray = []
	_check_week(errors, "week", week)
	var titan: Dictionary = _data["titan_balanced" if balanced else "titan"]
	if not errors.is_empty() or week <= titan["ranked_week"] or scales < 0 or shards < 0 \
			or mist_thread < 0:
		return false
	titan["ranked_week"] = week
	_data["currencies"]["scales"] += scales
	_data["currencies"]["mist_shards"] += shards
	_data["currencies"]["mist_thread"] += mist_thread
	_commit(now)
	return true


## Records a top 100 entry of the ISO week `week` (E6-8): `monster_ids` are exhausted for the week
## `fatigue_week`, added to those already resting that week, and `week` is kept as the first entry
## if there was none. An older fatigue week is not recorded. False, with no change, for an invalid
## week or id.
func record_top_100(week: String, fatigue_week: String, monster_ids: PackedStringArray,
		now: int) -> bool:
	var errors: PackedStringArray = []
	_check_week(errors, "week", week)
	_check_week(errors, "fatigue_week", fatigue_week)
	for id in monster_ids:
		_check_id(errors, "monster_ids", id)
	if week == "" or fatigue_week == "" or not errors.is_empty():
		return false
	var legends: Dictionary = _data["legends"]
	if legends["first_top_100_week"] == "":
		legends["first_top_100_week"] = week
	if fatigue_week >= legends["fatigue_week"]:
		var tired: Array = legends["exhausted"].duplicate() \
				if fatigue_week == legends["fatigue_week"] else []
		for id in monster_ids:
			if not id in tired and tired.size() < EXHAUSTED_MAX:
				tired.append(id)
		legends["fatigue_week"] = fatigue_week
		legends["exhausted"] = tired
	_commit(now)
	return true


## Counts `amount` more of the shop item `item_id` bought in the ISO week `week`; a new week starts
## from nothing. False, with no change, for an invalid week or item id, an amount <= 0 or a week
## before the one recorded. The price and the goods are paid by the caller in the same `batch`.
func record_shop_purchase(week: String, item_id: String, amount: int, now: int) -> bool:
	var errors: PackedStringArray = []
	_check_week(errors, "week", week)
	_check_id(errors, "item", item_id)
	var shop: Dictionary = _data["shop"]
	if week == "" or not errors.is_empty() or amount <= 0 or week < shop["week"]:
		return false
	if week != shop["week"]:
		shop["week"] = week
		shop["bought"] = {}
	shop["bought"][item_id] = shop["bought"].get(item_id, 0) + amount
	_commit(now)
	return true


## Adds a unique relic to the owned ones. False, with no change, for an invalid or owned id. The
## price is paid by the caller in the same `batch` (UniqueRelics).
func add_unique(id: String, now: int) -> bool:
	var errors: PackedStringArray = []
	_check_id(errors, "unique", id)
	if not errors.is_empty() or id in _data["uniques"]:
		return false
	_data["uniques"].append(id)
	_commit(now)
	return true


## Wears the owned unique relic `id` in `slot`: it leaves any other monster, and a forged relic in
## the slot is given back as the gold of its forge and levels. Returns the reasons it was refused.
func equip_unique(monster_id: String, slot: int, id: String, upgrades: Upgrades,
		now: int) -> PackedStringArray:
	var errors := _check_slot(monster_id, slot)
	if not errors.is_empty():
		return errors
	if not id in _data["uniques"]:
		return PackedStringArray(["unique relic \"%s\" is not owned" % id])
	var relics: Array = _data["monsters"][monster_id]["relics"]
	for other in RELIC_SLOTS:
		if other != slot and relics[other] != null and relics[other].has("unique"):
			return PackedStringArray(["a monster wears one unique relic"])
	if relics[slot] != null and relics[slot].get("unique") == id:
		return PackedStringArray(["\"%s\" is already worn there" % id])
	for owned: Dictionary in _data["monsters"].values():
		for i in RELIC_SLOTS:
			if owned["relics"][i] != null and owned["relics"][i].get("unique") == id:
				owned["relics"][i] = null
	if relics[slot] != null and relics[slot].has("stat"):
		var gold := upgrades.forge_gold()
		for plus in relics[slot]["plus"]:
			gold += upgrades.upgrade_gold(plus)
		_data["currencies"]["gold"] += gold
	relics[slot] = {"unique": id}
	_commit(now)
	return PackedStringArray()


## Empties a slot that holds a unique relic; it stays owned.
func unequip_unique(monster_id: String, slot: int, now: int) -> PackedStringArray:
	var errors := _check_slot(monster_id, slot)
	if not errors.is_empty():
		return errors
	var relic: Variant = _data["monsters"][monster_id]["relics"][slot]
	if relic == null or not relic.has("unique"):
		return PackedStringArray(["slot %d holds no unique relic" % slot])
	_data["monsters"][monster_id]["relics"][slot] = null
	_commit(now)
	return PackedStringArray()


## Replaces the profile snapshot: up to 5 owned monsters, each once, and their team power. When it
## is due is a core rule. False, with no change, otherwise.
func record_profile_snapshot(monster_ids: PackedStringArray, power: int, now: int) -> bool:
	var snapshot := {"taken_at": now, "team": Array(monster_ids), "power": power}
	var errors: PackedStringArray = []
	_check_snapshot(errors, snapshot)
	if not errors.is_empty() or not Array(monster_ids).all(owns):
		return false
	_data["profile_snapshot"] = snapshot
	_commit(now)
	return true


# --- for core mutations ------------------------------------------------------

## To call at the end of every core mutation.
func _commit(now: int) -> void:
	_data["updated_at"] = maxi(now, _data["updated_at"])
	if _batching:
		_batch_changed = true
	else:
		changed.emit()


# --- internals ---------------------------------------------------------------

## The quest entry of the day (the stored one, not a copy), {} if not drawn.
func _quest(quest_id: String) -> Dictionary:
	for quest: Dictionary in _data["dailies"]["quests"]:
		if quest["id"] == quest_id:
			return quest
	return {}


func _check_slot(monster_id: String, slot: int) -> PackedStringArray:
	if not owns(monster_id):
		return PackedStringArray(["unknown monster \"%s\"" % monster_id])
	if slot < 0 or slot >= RELIC_SLOTS:
		return PackedStringArray(["no relic slot %d" % slot])
	return PackedStringArray()


func _buy_relic(monster_id: String, slot: int, relic: Dictionary, gold: int, now: int) -> PackedStringArray:
	if get_currency("gold") < gold:
		return PackedStringArray(["not enough gold: %d of %d" % [get_currency("gold"), gold]])
	_data["currencies"]["gold"] -= gold
	_data["monsters"][monster_id]["relics"][slot] = relic
	_commit(now)
	return PackedStringArray()


static func _new_monster(now: int) -> Dictionary:
	var relics := []
	relics.resize(RELIC_SLOTS)
	var talents := []
	talents.resize(TALENT_TIERS)
	return {"level": LEVEL_MIN, "stars": 0, "relics": relics, "talents": talents,
			"obtained_at": now, "rare_colours": false, "rare_shown": false,
			"awakened_shown": true}


func _credit(balances: Dictionary, key: String, amount: int, now: int) -> bool:
	if amount <= 0:
		return false
	balances[key] = balances.get(key, 0) + amount
	_commit(now)
	return true


func _debit(balances: Dictionary, key: String, amount: int, now: int) -> bool:
	if amount <= 0 or balances.get(key, 0) < amount:
		return false
	balances[key] -= amount
	_commit(now)
	return true


func _gain_storyteller_xp(amount: int, leveling: Leveling) -> int:
	var storyteller: Dictionary = _data["storyteller"]
	storyteller["xp"] += amount
	var gained := 0
	while storyteller["xp"] >= leveling.rank_xp_to_next(storyteller["rank"]):
		storyteller["xp"] -= leveling.rank_xp_to_next(storyteller["rank"])
		storyteller["rank"] += 1
		gained += 1
	return gained


## One migration step, from `data.version` to `data.version + 1`. Add one `match` branch per
## version bump; never edit an existing branch (C3 §4).
static func _migrate_step(data: Dictionary) -> Dictionary:
	match data["version"]:
		1:
			data["campaign"] = _new_campaign()
			data["well"] = {"floor": 0}
			data["version"] = 2
		2:
			data["echo"] = _new_echo()
			data["titan"] = {"week": "", "attempts": 0, "best": 0, "stock": 0, "stock_day": ""}
			data["version"] = 3
		3:
			# A damaged section is left for validate() to refuse.
			if data.get("titan") is Dictionary:
				data["titan"].merge({"tier": 0, "ranked_week": ""})
			data["titan_balanced"] = _new_titan()
			data["version"] = 4
		4:
			data["legends"] = _new_legends()
			data["version"] = 5
		5:
			data["profile_snapshot"] = _new_snapshot()
			data["version"] = 6
		6:
			# Stored monster XP becomes Souls, 1:1. A damaged section is left for validate() to refuse.
			var souls := 0
			if data.get("monsters") is Dictionary:
				for monster: Variant in data["monsters"].values():
					if monster is Dictionary:
						var xp: Variant = monster.get("xp", 0)
						souls += xp if xp is int else 0
						monster.erase("xp")
			if data.get("currencies") is Dictionary:
				data["currencies"]["souls"] = souls
			data["version"] = 7
		7:
			data["shop"] = _new_shop()
			data["version"] = 8
		8:
			data["uniques"] = []
			data["version"] = 9
		9:
			data["titles"] = _new_titles()
			data["version"] = 10
		10:
			# A damaged section is left for validate() to refuse.
			if data.get("storyteller") is Dictionary:
				data["storyteller"].merge(
						{"appearance": StorytellerGear.BASE_LOOK, "equipped": _new_equipped()})
			if data.get("currencies") is Dictionary:
				data["currencies"].merge({"cloth": 0, "mist_thread": 0})
			data["gear"] = []
			data["gear_collection"] = []
			var team: Variant = data.get("team")
			data["arena_defense"] = team.duplicate(true) if team is Array else []
			data["version"] = 11
		11:
			data["mode_teams"] = {}
			data["version"] = 12
		12:
			data["side_games"] = {}
			data["version"] = 13
		13:
			# A damaged section is left for validate() to refuse.
			if data.get("monsters") is Dictionary:
				for monster: Variant in data["monsters"].values():
					if monster is Dictionary:
						monster.merge({"rare_colours": false, "rare_shown": false})
			data["grimoire_rewards"] = {}
			data["version"] = 14
		14:
			data["saved_teams"] = _new_saved_teams()
			data["version"] = 15
		15:
			# A damaged section is left for validate() to refuse.
			if data.get("dailies") is Dictionary and not data["dailies"].is_empty():
				data["dailies"]["chest"] = false
			data["version"] = 16
		16:
			data["region_chests"] = {}
			data["version"] = 17
		17:
			data["arena_seasons"] = {}
			data["version"] = 18
		18:
			data["duos_seen"] = []
			data["version"] = 19
		19:
			data["friendship"] = _new_friendship()
			data["version"] = 20
		20:
			data["story_choices"] = {}
			data["version"] = 21
		21:
			data["guardian_wins"] = {}
			data["version"] = 22
		22:
			data["fishing_log"] = _new_fishing_log()
			data["version"] = 23
		23:
			# A damaged section is left for validate() to refuse.
			if data.get("monsters") is Dictionary:
				for monster: Variant in data["monsters"].values():
					if monster is Dictionary:
						monster.merge({"awakened_shown": true})
			data["version"] = 24
		24:
			if data.get("dailies") is Dictionary and not data["dailies"].is_empty():
				data["dailies"].merge({"duo_paid": ""})
			data["version"] = 25
		25:
			data["outfits"] = _new_outfits()
			data["version"] = 26
		26:
			data["vigil"] = _new_vigil()
			data["version"] = 27
		_:
			push_error("PlayerState: no migration from version %d" % data["version"])
			data["version"] = VERSION
	return data


## A stale saved team is never an error: unowned units and unknown modes are left out on load.
static func _drop_stale_mode_teams(data: Dictionary) -> void:
	var teams: Variant = data.get("mode_teams")
	var monsters: Variant = data.get("monsters")
	if not teams is Dictionary or not monsters is Dictionary:
		return
	for mode: String in teams.keys():
		var team: Variant = teams[mode]
		if not mode in TEAM_MODES:
			teams.erase(mode)
		elif team is Array:
			teams[mode] = team.filter(func(unit: Variant) -> bool:
				return not unit is Dictionary or monsters.has(unit.get("monster_id")))
			if teams[mode].is_empty():
				teams.erase(mode)


static func _new_saved_teams() -> Array:
	var slots := []
	slots.resize(SAVED_TEAM_SLOTS)
	return slots


## Like the mode teams: unowned units are left out on load, and a slot left with none is freed.
static func _drop_stale_saved_teams(data: Dictionary) -> void:
	var slots: Variant = data.get("saved_teams")
	var monsters: Variant = data.get("monsters")
	if not slots is Array or not monsters is Dictionary:
		return
	for i in slots.size():
		if not slots[i] is Dictionary or not slots[i].get("units") is Array:
			continue
		var units: Array = slots[i]["units"]
		var kept := units.filter(func(unit: Variant) -> bool:
			return not unit is Dictionary or monsters.has(unit.get("monster_id")))
		if kept.is_empty() and not units.is_empty():
			slots[i] = null
		else:
			slots[i]["units"] = kept


static func _check_saved_teams(errors: PackedStringArray, slots: Array,
		monsters: Dictionary) -> void:
	if slots.size() != SAVED_TEAM_SLOTS:
		errors.append("saved_teams must have %d slots" % SAVED_TEAM_SLOTS)
	for i in slots.size():
		if slots[i] == null:
			continue
		var found := PackedStringArray()
		_check_saved_team(found, slots[i], monsters)
		for error in found:
			errors.append("saved_teams[%d]: %s" % [i, error])


static func _check_saved_team(errors: PackedStringArray, slot: Variant,
		monsters: Dictionary) -> void:
	if not slot is Dictionary or not slot.get("name") is String or not slot.get("units") is Array:
		errors.append("a slot is null or {name, units}")
		return
	_check_keys(errors, "slot", slot, ["name", "units"])
	var length: int = slot["name"].strip_edges().length()
	if length < 1 or length > SAVED_TEAM_NAME_MAX:
		errors.append("name must be 1 to %d characters" % SAVED_TEAM_NAME_MAX)
	if slot["units"].is_empty():
		errors.append("a saved team has at least one unit")
	_check_team(errors, slot["units"], monsters)


static func _check_mode_teams(errors: PackedStringArray, teams: Dictionary,
		monsters: Dictionary) -> void:
	for mode: Variant in teams:
		if not mode in TEAM_MODES or not teams[mode] is Array:
			errors.append("mode_teams: bad entry %s" % str(mode))
			continue
		var found := PackedStringArray()
		_check_team(found, teams[mode], monsters)
		for error in found:
			errors.append("mode_teams.%s: %s" % [mode, error])


static func _new_equipped() -> Dictionary:
	var equipped := {}
	for slot in GEAR_SLOTS:
		equipped[slot] = null
	return equipped


func _gear_index(model: String, rarity: String, plus: int) -> int:
	var stacks: Array = _data["gear"]
	for i in stacks.size():
		if stacks[i]["model"] == model and stacks[i]["rarity"] == rarity and stacks[i]["plus"] == plus:
			return i
	return -1


static func _check_gear(errors: PackedStringArray, data: Dictionary) -> void:
	var keys := {}
	for stack: Variant in _section(errors, data, "gear", TYPE_ARRAY):
		if not stack is Dictionary:
			errors.append("gear: a stack must be an object")
			continue
		_check_id(errors, "gear.model", stack.get("model"))
		if not stack.get("rarity") in GEAR_RARITIES:
			errors.append("gear: unknown rarity")
		_check_range(errors, "gear.plus", stack.get("plus"), 0, GEAR_PLUS_MAX)
		_check_range(errors, "gear.count", stack.get("count"), 1, -1)
		var key := "%s:%s:%s" % [stack.get("model"), stack.get("rarity"), stack.get("plus")]
		if keys.has(key):
			errors.append("gear: stack \"%s\" twice" % key)
		keys[key] = true
	var seen := {}
	for pair: Variant in _section(errors, data, "gear_collection", TYPE_ARRAY):
		if not pair is String or pair.get_slice_count(":") != 2 \
				or not pair.get_slice(":", 1) in GEAR_RARITIES or seen.has(pair):
			errors.append("gear_collection: bad or repeated \"%s\"" % str(pair))
		seen[pair] = true
	var storyteller: Variant = data.get("storyteller")
	if not storyteller is Dictionary:
		return
	_check_id(errors, "storyteller.appearance", storyteller.get("appearance"))
	var equipped: Variant = storyteller.get("equipped")
	if not equipped is Dictionary:
		errors.append("storyteller.equipped must be an object")
		return
	_check_keys(errors, "storyteller.equipped", equipped, GEAR_SLOTS)
	for slot: String in GEAR_SLOTS:
		var worn: Variant = equipped.get(slot)
		if worn != null and not keys.has(worn):
			errors.append("storyteller.equipped.%s: item not in the inventory" % slot)


static func _normalize(value: Variant) -> Variant:
	if value is float and is_equal_approx(value, roundf(value)) and absf(value) < 9.0e15:
		return int(value)
	if value is Dictionary:
		for key: Variant in value:
			value[key] = _normalize(value[key])
	elif value is Array:
		for i in value.size():
			value[i] = _normalize(value[i])
	return value


static func _section(errors: PackedStringArray, data: Dictionary, key: String, type: int) -> Variant:
	var value: Variant = data.get(key)
	if typeof(value) != type:
		errors.append("%s missing or not an %s" % [key, "object" if type == TYPE_DICTIONARY else "array"])
		if type == TYPE_DICTIONARY:
			return {}
		return []
	return value


static func _check_monster(errors: PackedStringArray, where: String, monster: Variant) -> void:
	if not monster is Dictionary:
		errors.append("%s must be an object" % where)
		return
	# The look keys may be missing: the rare colours read as false, the awakened form as true.
	var keys := ["level", "stars", "relics", "talents", "obtained_at"]
	for key: String in ["rare_colours", "rare_shown", "awakened_shown"]:
		if monster.has(key):
			keys.append(key)
			_check_flag(errors, "%s.%s" % [where, key], monster[key])
	_check_keys(errors, where, monster, keys)
	if is_same(monster.get("rare_shown"), true) and not is_same(monster.get("rare_colours"), true):
		errors.append("%s.rare_shown needs rare_colours" % where)
	_check_range(errors, where + ".level", monster.get("level"), LEVEL_MIN, LEVEL_MAX)
	_check_range(errors, where + ".stars", monster.get("stars"), 0, STARS_MAX)
	_check_count(errors, where + ".obtained_at", monster.get("obtained_at"))
	var relics: Variant = monster.get("relics")
	if not relics is Array or relics.size() != RELIC_SLOTS:
		errors.append("%s.relics must have %d slots" % [where, RELIC_SLOTS])
	else:
		for i in RELIC_SLOTS:
			var relic: Variant = relics[i]
			if relic == null:
				continue
			if not relic is Dictionary:
				errors.append("%s.relics[%d] must be null or an object" % [where, i])
				continue
			if relic.has("unique"):
				_check_keys(errors, "%s.relics[%d]" % [where, i], relic, ["unique"])
				_check_id(errors, "%s.relics[%d].unique" % [where, i], relic["unique"])
				continue
			_check_id(errors, "%s.relics[%d].stat" % [where, i], relic.get("stat"))
			_check_range(errors, "%s.relics[%d].plus" % [where, i], relic.get("plus"), 0, RELIC_PLUS_MAX)
	var talents: Variant = monster.get("talents")
	if not talents is Array or talents.size() != TALENT_TIERS:
		errors.append("%s.talents must have %d tiers" % [where, TALENT_TIERS])
	else:
		for i in TALENT_TIERS:
			if talents[i] != null:
				_check_id(errors, "%s.talents[%d]" % [where, i], talents[i])


## Owned uniques are ids, each once; each is worn once at most, only if owned, one per monster.
static func _check_uniques(errors: PackedStringArray, data: Dictionary) -> void:
	var owned: Array = _section(errors, data, "uniques", TYPE_ARRAY)
	var seen := {}
	for id: Variant in owned:
		_check_id(errors, "uniques", id)
		if seen.has(id):
			errors.append("uniques: \"%s\" twice" % str(id))
		seen[id] = true
	var worn := {}
	var monsters: Variant = data.get("monsters")
	if not monsters is Dictionary:
		return
	for monster: Variant in monsters.values():
		if not monster is Dictionary or not monster.get("relics") is Array:
			continue
		var on_this := 0
		for relic: Variant in monster["relics"]:
			if not relic is Dictionary or not relic.has("unique"):
				continue
			on_this += 1
			if not seen.has(relic["unique"]) or worn.has(relic["unique"]):
				errors.append("relics: unique \"%s\" is not owned or worn twice" % str(relic["unique"]))
			worn[relic["unique"]] = true
		if on_this > 1:
			errors.append("relics: a monster wears one unique relic")


static func _check_team(errors: PackedStringArray, team: Array, monsters: Dictionary) -> void:
	if team.size() > TEAM_SIZE_MAX:
		errors.append("team has more than %d units" % TEAM_SIZE_MAX)
	var cells := {}
	var ids := {}
	for i in team.size():
		var unit: Variant = team[i]
		var where := "team[%d]" % i
		if not unit is Dictionary:
			errors.append("%s must be an object" % where)
			continue
		var id: Variant = unit.get("monster_id")
		if not monsters.has(id):
			errors.append("%s: monster %s is not owned" % [where, str(id)])
		elif ids.has(id):
			errors.append("%s: monster %s is placed twice" % [where, str(id)])
		ids[id] = true
		var row: Variant = unit.get("row")
		var col: Variant = unit.get("col")
		if not row is int or not col is int or row < 0 or row >= GRID_ROWS or col < 0 or col >= GRID_COLS:
			errors.append("%s: cell out of the 2x3 grid" % where)
		else:
			var cell := "%d,%d" % [row, col]
			if cells.has(cell):
				errors.append("%s: cell %s already taken" % [where, cell])
			cells[cell] = true
		var orders: Variant = unit.get("orders", {})
		if not orders is Dictionary:
			errors.append("%s.orders must be an object" % where)
		else:
			if orders.has("target") and not orders["target"] in TARGET_ORDERS:
				errors.append("%s: unknown target order" % where)
			if orders.has("ultimate") and not orders["ultimate"] in ULTIMATE_ORDERS:
				errors.append("%s: unknown ultimate order" % where)


static func _new_echo() -> Dictionary:
	return {"day": "", "attempts": 0, "best": 0}


static func _new_titan() -> Dictionary:
	return {"week": "", "attempts": 0, "best": 0, "stock": 0, "stock_day": "", "tier": 0,
			"ranked_week": ""}


## An attempts section: exactly the keys of `empty`; "week" is "YYYY-Www" or "", the days are game
## days or "", everything else a count.
static func _check_attempts(errors: PackedStringArray, where: String, value: Dictionary,
		empty: Dictionary) -> void:
	_check_keys(errors, where, value, empty.keys())
	for key: String in empty:
		var path := "%s.%s" % [where, key]
		if key == "week" or key == "ranked_week":
			_check_week(errors, path, value.get(key))
		elif empty[key] is String:
			_check_day(errors, path, value.get(key))
		else:
			_check_count(errors, path, value.get(key))


static func _check_week(errors: PackedStringArray, where: String, value: Variant) -> void:
	if value is String and value == "":
		return
	if not value is String or value.length() != 8 or value.substr(4, 2) != "-W" \
			or not value.substr(0, 4).is_valid_int() or not value.substr(6, 2).is_valid_int():
		errors.append("%s must be YYYY-Www" % where)


## Every key is optional; a present game has all its fields (C3 §7).
static func _check_side_games(errors: PackedStringArray, games: Dictionary) -> void:
	for key: Variant in games:
		var where := "side_games.%s" % str(key)
		if key == "pages":
			_check_list(errors, where, games[key], false, true)
			continue
		if not key in SIDE_GAMES or not games[key] is Dictionary:
			errors.append("%s is not in the contract" % where)
			continue
		var game: Dictionary = games[key]
		match key:
			"mine":
				_check_keys(errors, where, game,
						["week", "day", "picks", "opened", "revealed", "tools", "chest_taken"])
				_check_week(errors, where + ".week", game.get("week"))
				_check_day(errors, where + ".day", game.get("day"))
				_check_count(errors, where + ".picks", game.get("picks"))
				_check_list(errors, where + ".opened", game.get("opened"), true, true)
				_check_list(errors, where + ".revealed", game.get("revealed"), true, true)
				_check_flag(errors, where + ".chest_taken", game.get("chest_taken"))
				var tools: Variant = game.get("tools")
				if not tools is Dictionary:
					errors.append(where + ".tools must be an object")
					continue
				_check_keys(errors, where + ".tools", tools, ["dynamite", "drill", "lantern"])
				for tool_id: Variant in tools:
					_check_count(errors, "%s.tools.%s" % [where, tool_id], tools[tool_id])
			"challenge":
				_check_keys(errors, where, game, ["day", "done", "best_turns"])
				_check_day(errors, where + ".day", game.get("day"))
				_check_flag(errors, where + ".done", game.get("done"))
				_check_count(errors, where + ".best_turns", game.get("best_turns"))
			"fishing":
				_check_keys(errors, where, game, ["day", "casts_left", "catches"])
				_check_day(errors, where + ".day", game.get("day"))
				_check_count(errors, where + ".casts_left", game.get("casts_left"))
				_check_list(errors, where + ".catches", game.get("catches"), false, false)
			"garden":
				_check_keys(errors, where, game, ["plots"])
				var plots: Variant = game.get("plots")
				if not plots is Array:
					errors.append(where + ".plots must be an array")
					continue
				for plot: Variant in plots:
					if plot == null:
						continue
					if not plot is Dictionary:
						errors.append(where + ".plots holds a bad plot")
						continue
					_check_keys(errors, where + ".plots", plot, ["seed", "planted_at"])
					_check_id(errors, where + ".plots.seed", plot.get("seed"))
					_check_count(errors, where + ".plots.planted_at", plot.get("planted_at"))
			"lost_echoes":
				_check_keys(errors, where, game, ["week", "floor"])
				_check_week(errors, where + ".week", game.get("week"))
				_check_count(errors, where + ".floor", game.get("floor"))
			"race":
				_check_keys(errors, where, game, ["day", "entry", "placing"])
				_check_day(errors, where + ".day", game.get("day"))
				_check_range(errors, where + ".placing", game.get("placing"), 0, 6)
				var runner: Variant = game.get("entry")
				if runner == null:
					continue
				if not runner is Dictionary:
					errors.append(where + ".entry must be an object or null")
					continue
				_check_keys(errors, where + ".entry", runner, ["monster_id", "bet"])
				_check_id(errors, where + ".entry.monster_id", runner.get("monster_id"))
				_check_count(errors, where + ".entry.bet", runner.get("bet"))


## Region ids -> percent steps (1 to 100), each once.
static func _check_grimoire_rewards(errors: PackedStringArray, rewards: Dictionary) -> void:
	for region: Variant in rewards:
		var where := "grimoire_rewards.%s" % str(region)
		_check_id(errors, "grimoire_rewards", region)
		_check_list(errors, where, rewards[region], true, true)
		if rewards[region] is Array:
			for step: Variant in rewards[region]:
				_check_range(errors, where, step, 1, 100)


static func _is_month(text: String) -> bool:
	return text.length() == 7 and text[4] == "-" and text.substr(0, 4).is_valid_int() \
			and text.substr(5).is_valid_int() and int(text.substr(5)) >= 1 and int(text.substr(5)) <= 12


## Season ids -> grade ids.
static func _new_friendship() -> Dictionary:
	return {"points": {}, "day": "", "fight_points": {}, "petted": [], "pages_read": []}


static func _check_friendship(errors: PackedStringArray, friendship: Dictionary) -> void:
	for key: String in ["points", "fight_points"]:
		var values: Variant = friendship.get(key)
		if not values is Dictionary:
			errors.append("friendship.%s missing or not an object" % key)
			continue
		for id: Variant in values:
			_check_id(errors, "friendship.%s" % key, id)
			_check_count(errors, "friendship.%s.%s" % [key, str(id)], values[id])
	for key: String in ["petted", "pages_read"]:
		var ids: Variant = friendship.get(key)
		if not ids is Array:
			errors.append("friendship.%s missing or not an array" % key)
			continue
		var seen := {}
		for id: Variant in ids:
			_check_id(errors, "friendship.%s" % key, id)
			if seen.has(id):
				errors.append("friendship.%s: \"%s\" is there twice" % [key, str(id)])
			seen[id] = true
	var day: Variant = friendship.get("day")
	if not day is String:
		errors.append("friendship.day missing or not a string")
	elif not day.is_empty():
		_check_day(errors, "friendship.day", day)


static func _new_fishing_log() -> Dictionary:
	return {"xp": 0, "caught": {}}


static func _check_fishing_log(errors: PackedStringArray, log: Dictionary) -> void:
	_check_keys(errors, "fishing_log", log, ["xp", "caught"])
	_check_count(errors, "fishing_log.xp", log.get("xp"))
	var caught: Variant = log.get("caught")
	if not caught is Dictionary:
		errors.append("fishing_log.caught must be an object")
		return
	for id: Variant in caught:
		_check_id(errors, "fishing_log.caught", id)
		_check_count(errors, "fishing_log.caught.%s" % str(id), caught[id])


static func _check_story_choices(errors: PackedStringArray, choices: Dictionary) -> void:
	for id: Variant in choices:
		_check_id(errors, "story_choices", id)
		var answer: Variant = choices[id]
		if not answer is int or not answer in [1, 2]:
			errors.append("story_choices.%s must be 1 or 2" % str(id))


static func _check_guardian_wins(errors: PackedStringArray, wins: Dictionary) -> void:
	for region: Variant in wins:
		_check_id(errors, "guardian_wins", region)
		var where := "guardian_wins.%s" % str(region)
		var win: Variant = wins[region]
		if not win is Dictionary:
			errors.append(where + " must be an object")
			continue
		_check_keys(errors, where, win, ["day", "by"])
		var day: Variant = win.get("day")
		if not day is String or not is_day(day):
			errors.append(where + ".day is not a game day")
		var by: Variant = win.get("by")
		if not by is String or (by != "" and not _is_snake_case(by)):
			errors.append(where + ".by is not a monster id")


static func _check_duos_seen(errors: PackedStringArray, seen: Array) -> void:
	var found := {}
	for id: Variant in seen:
		if not id is String:
			errors.append("duos_seen: \"%s\" is not a link id" % str(id))
			continue
		_check_id(errors, "duos_seen", id)
		if found.has(id):
			errors.append("duos_seen: \"%s\" is there twice" % id)
		found[id] = true


static func _check_arena_seasons(errors: PackedStringArray, seasons: Dictionary) -> void:
	for season: Variant in seasons:
		if not season is String or not _is_month(season):
			errors.append("arena_seasons: \"%s\" is not a month" % str(season))
		_check_id(errors, "arena_seasons", seasons[season])


## Region ids -> star thresholds (>= 1), each once.
static func _check_region_chests(errors: PackedStringArray, chests: Dictionary) -> void:
	for region: Variant in chests:
		var where := "region_chests.%s" % str(region)
		_check_id(errors, "region_chests", region)
		_check_list(errors, where, chests[region], true, true)
		if chests[region] is Array:
			for stars: Variant in chests[region]:
				if stars is int and stars < 1:
					errors.append("%s: a threshold is at least 1" % where)


## A list of ints >= 0 (`numbers`) or of snake_case ids, without duplicates when `unique`.
static func _check_list(errors: PackedStringArray, where: String, value: Variant, numbers: bool,
		unique: bool) -> void:
	if not value is Array:
		errors.append("%s must be an array" % where)
		return
	var seen := {}
	for item: Variant in value:
		if numbers:
			_check_count(errors, where, item)
		else:
			_check_id(errors, where, item)
		if unique and seen.has(item):
			errors.append("%s: %s twice" % [where, str(item)])
		seen[item] = true


static func _check_flag(errors: PackedStringArray, where: String, value: Variant) -> void:
	if not value is bool:
		errors.append("%s must be a bool" % where)


static func _new_outfits() -> Dictionary:
	return {"owned": [BASE_OUTFIT], "worn": BASE_OUTFIT}


## Owned outfits are ids, each once; an unknown or not owned worn id is read as the base one.
static func _check_outfits(errors: PackedStringArray, data: Dictionary) -> void:
	var outfits: Dictionary = _section(errors, data, "outfits", TYPE_DICTIONARY)
	if not data.get("outfits") is Dictionary:
		return
	_check_keys(errors, "outfits", outfits, ["owned", "worn"])
	_check_id(errors, "outfits.worn", outfits.get("worn"))
	var owned: Variant = outfits.get("owned")
	if not owned is Array:
		errors.append("outfits.owned must be an array")
		return
	var seen := {}
	for id: Variant in owned:
		_check_id(errors, "outfits.owned", id)
		if seen.has(id):
			errors.append("outfits.owned: \"%s\" twice" % str(id))
		seen[id] = true


static func _new_vigil() -> Dictionary:
	return {"paid_day": "", "run": {}}


## `run` is {} outside a run. Which powers, monsters and levels it names is checked by `Vigil`.
static func _check_vigil(errors: PackedStringArray, data: Dictionary) -> void:
	var vigil: Dictionary = _section(errors, data, "vigil", TYPE_DICTIONARY)
	if not data.get("vigil") is Dictionary:
		return
	_check_keys(errors, "vigil", vigil, ["paid_day", "run"])
	var day: Variant = vigil.get("paid_day")
	if not day is String or (day != "" and not is_day(day)):
		errors.append("vigil.paid_day must be a day or \"\"")
	var run: Variant = vigil.get("run")
	if not run is Dictionary:
		errors.append("vigil.run must be an object")
		return
	if run.is_empty():
		return
	_check_keys(errors, "vigil.run", run, ["seed", "level", "team", "foes", "fight", "health",
			"powers", "offer", "gold", "souls", "fragments"])
	for key: String in ["seed", "level", "fight", "gold", "souls"]:
		_check_count(errors, "vigil.run." + key, run.get(key))
	for key: String in ["team", "foes", "offer"]:
		if not run.get(key) is Array:
			errors.append("vigil.run.%s must be an array" % key)
	for key: String in ["health", "powers", "fragments"]:
		if not run.get(key) is Dictionary:
			errors.append("vigil.run.%s must be an object" % key)
			continue
		for id: Variant in run[key]:
			_check_count(errors, "vigil.run.%s.%s" % [key, id], run[key][id])


## Copy of the Veillée section (C3 §21): {paid_day, run}.
func get_vigil() -> Dictionary:
	return _data["vigil"].duplicate(true)


## Replaces the Veillée section; only `Vigil` writes it. False, with no change, when it is invalid.
func set_vigil(vigil: Dictionary, now: int) -> bool:
	var errors: PackedStringArray = []
	_check_vigil(errors, {"vigil": vigil})
	if not errors.is_empty():
		return false
	_data["vigil"] = vigil.duplicate(true)
	_commit(now)
	return true


static func _new_titles() -> Dictionary:
	return {"owned": [], "worn": ""}


## Owned titles are ids, each once; the worn one is owned, or "".
static func _check_titles(errors: PackedStringArray, data: Dictionary) -> void:
	var titles: Dictionary = _section(errors, data, "titles", TYPE_DICTIONARY)
	if titles.is_empty():
		return
	_check_keys(errors, "titles", titles, ["owned", "worn"])
	var owned: Variant = titles.get("owned")
	if not owned is Array:
		errors.append("titles.owned must be an array")
		return
	var seen := {}
	for id: Variant in owned:
		_check_id(errors, "titles.owned", id)
		if seen.has(id):
			errors.append("titles.owned: \"%s\" twice" % str(id))
		seen[id] = true
	var worn: Variant = titles.get("worn")
	if not worn is String or (worn != "" and not seen.has(worn)):
		errors.append("titles.worn must be \"\" or an owned title")


static func _new_legends() -> Dictionary:
	return {"fatigue_week": "", "exhausted": [], "first_top_100_week": ""}


static func _check_legends(errors: PackedStringArray, legends: Dictionary) -> void:
	_check_keys(errors, "legends", legends, _new_legends().keys())
	for key: String in ["fatigue_week", "first_top_100_week"]:
		_check_week(errors, "legends." + key, legends.get(key))
	var exhausted: Variant = legends.get("exhausted")
	if not exhausted is Array or exhausted.size() > EXHAUSTED_MAX:
		errors.append("legends.exhausted must be at most %d ids" % EXHAUSTED_MAX)
		return
	var seen := {}
	for id: Variant in exhausted:
		_check_id(errors, "legends.exhausted", id)
		if seen.has(id):
			errors.append("legends.exhausted: \"%s\" twice" % str(id))
		seen[id] = true


static func _new_shop() -> Dictionary:
	return {"week": "", "bought": {}}


static func _check_shop(errors: PackedStringArray, shop: Dictionary) -> void:
	_check_keys(errors, "shop", shop, _new_shop().keys())
	_check_week(errors, "shop.week", shop.get("week"))
	var bought: Variant = shop.get("bought")
	if not bought is Dictionary:
		errors.append("shop.bought must be an object")
		return
	for id: Variant in bought:
		_check_id(errors, "shop.bought", id)
		_check_count(errors, "shop.bought.%s" % str(id), bought[id])


static func _new_snapshot() -> Dictionary:
	return {"taken_at": 0, "team": [], "power": 0}


static func _check_snapshot(errors: PackedStringArray, snapshot: Dictionary) -> void:
	_check_keys(errors, "profile_snapshot", snapshot, _new_snapshot().keys())
	_check_count(errors, "profile_snapshot.taken_at", snapshot.get("taken_at"))
	_check_count(errors, "profile_snapshot.power", snapshot.get("power"))
	var team: Variant = snapshot.get("team")
	if not team is Array or team.size() > TEAM_SIZE_MAX:
		errors.append("profile_snapshot.team must be at most %d ids" % TEAM_SIZE_MAX)
		return
	var seen := {}
	for id: Variant in team:
		_check_id(errors, "profile_snapshot.team", id)
		if seen.has(id):
			errors.append("profile_snapshot.team: %s twice" % str(id))
		seen[id] = true


static func _new_campaign() -> Dictionary:
	return {"stars": {}, "sweeps": {"day": "", "count": 0}}


static func _check_campaign(errors: PackedStringArray, campaign: Dictionary) -> void:
	_check_keys(errors, "campaign", campaign, ["stars", "sweeps"])
	var stars: Variant = campaign.get("stars")
	if not stars is Dictionary:
		errors.append("campaign.stars must be an object")
	else:
		for id: Variant in stars:
			_check_id(errors, "campaign.stars", id)
			_check_range(errors, "campaign.stars.%s" % id, stars[id], 1, LEVEL_STARS_MAX)
	var sweeps: Variant = campaign.get("sweeps")
	if not sweeps is Dictionary:
		errors.append("campaign.sweeps must be an object")
		return
	_check_keys(errors, "campaign.sweeps", sweeps, ["day", "count"])
	_check_day(errors, "campaign.sweeps.day", sweeps.get("day"))
	_check_count(errors, "campaign.sweeps.count", sweeps.get("count"))


static func _check_keys(errors: PackedStringArray, where: String, value: Dictionary, expected: Array) -> void:
	for key: Variant in expected:
		if not value.has(key):
			errors.append("%s.%s missing" % [where, key])
	for key: Variant in value:
		if not key in expected:
			errors.append("%s.%s is not in the contract" % [where, key])


static func _check_count(errors: PackedStringArray, where: String, value: Variant) -> void:
	_check_range(errors, where, value, 0, -1)


## Integer in [low, high]; high = -1 means no upper bound.
static func _check_range(errors: PackedStringArray, where: String, value: Variant, low: int, high: int) -> void:
	if not value is int or value < low or (high >= 0 and value > high):
		errors.append("%s must be an integer in [%d, %s]" % [where, low, "∞" if high < 0 else str(high)])


static func _check_id(errors: PackedStringArray, where: String, value: Variant) -> void:
	if not value is String or not _is_snake_case(value):
		errors.append("%s: %s is not a snake_case id" % [where, str(value)])


static func _check_day(errors: PackedStringArray, where: String, value: Variant) -> void:
	if not value is String:
		errors.append("%s must be a string" % where)
		return
	if value.is_empty():
		return
	var parts: PackedStringArray = value.split("-")
	if value.length() != 10 or parts.size() != 3 or not (parts[0] + parts[1] + parts[2]).is_valid_int():
		errors.append("%s: %s is not YYYY-MM-DD" % [where, value])


## True for a game day "YYYY-MM-DD" (C3 §1).
static func is_day(value: String) -> bool:
	var errors: PackedStringArray = []
	_check_day(errors, "day", value)
	return errors.is_empty() and not value.is_empty()


static func _is_snake_case(value: String) -> bool:
	if value.is_empty() or not value[0] in "abcdefghijklmnopqrstuvwxyz":
		return false
	for character in value:
		if not character in "abcdefghijklmnopqrstuvwxyz0123456789_":
			return false
	return true
