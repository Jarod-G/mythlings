class_name Titles
extends RefCounted
## The player titles (E6-42), from `titles.csv`: each is unlocked by a goal the player reaches, then
## worn under the name (profile, leaderboards). The goal is a `kind` and a `value`, checked against
## the `PlayerState`. Titles of the Arena come with their own goal (E6-41).

const DAY_SECONDS := 86400
const RARITIES: Array[String] = ["common", "rare", "epic", "legendary"]
## The goal kinds: what `value` counts.
const KINDS: Array[String] = ["days_played", "levels_cleared", "captured", "rank", "well_floor",
		"max_awakening", "uniques", "titan_top100", "region_complete",
		"arena_rank"]
## A `region_complete` title is named after its region: `keeper_<region>`.
const REGION_PREFIX := "keeper_"

var _items := {}  # id -> row, in file order


## `table` is the DataLoader "titles" table. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary) -> void:
	for id: String in table:
		var row: Dictionary = table[id]
		if not row["kind"] in KINDS or not row["rarity"] in RARITIES or row["value"] <= 0:
			loader.errors.append("titles: %s: unknown kind or rarity, or value not above 0" % id)
		else:
			_items[id] = row


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Titles:
	return Titles.new(loader, loader.load_table("titles", data_dir))


## Every title: {id, kind, value, rarity}, in file order.
func items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in _items.values():
		result.append(row.duplicate())
	return result


func has(id: String) -> bool:
	return _items.has(id)


func get_title(id: String) -> Dictionary:
	return _items.get(id, {}).duplicate()


## Whether `state` reaches the goal of `id` at `now`.
func is_met(state: PlayerState, id: String, now: int) -> bool:
	if not _items.has(id):
		return false
	var need: int = _items[id]["value"]
	match _items[id]["kind"]:
		"days_played":
			return now - state.get_created_at() >= need * DAY_SECONDS
		"levels_cleared":
			return state.get_campaign_stars().size() >= need
		"captured":
			return state.get_monster_ids().size() >= need
		"rank":
			return state.get_storyteller_rank() >= need
		"well_floor":
			return state.get_well_floor() >= need
		"max_awakening":
			return Array(state.get_monster_ids()).any(func(monster: String) -> bool:
				return state.get_monster(monster)["stars"] >= PlayerState.STARS_MAX)
		"uniques":
			return state.get_uniques().size() >= need
		"titan_top100":
			return state.get_legends()["first_top_100_week"] != ""
		"region_complete":
			return GrimoireRewards.is_claimed(state, id.trim_prefix(REGION_PREFIX), need)
	return false


## How far `state` is from the goal of `id` at `now`: `{"have", "need"}`, `have` never above `need`.
## Goals that are done or not (max awakening, Titan top 100) count 0 or 1 of 1.
func progress(state: PlayerState, id: String, now: int) -> Dictionary:
	if not _items.has(id):
		return {"have": 0, "need": 1}
	var need: int = _items[id]["value"]
	var have := 0
	match _items[id]["kind"]:
		"days_played":
			have = (now - state.get_created_at()) / DAY_SECONDS
		"levels_cleared":
			have = state.get_campaign_stars().size()
		"captured":
			have = state.get_monster_ids().size()
		"rank":
			have = state.get_storyteller_rank()
		"well_floor":
			have = state.get_well_floor()
		"uniques":
			have = state.get_uniques().size()
		_:
			need = 1
			have = 1 if is_met(state, id, now) else 0
	return {"have": clampi(have, 0, need), "need": need}


## Gives `state` every title whose goal it now reaches. The ids that are new, in file order.
func unlock_new(state: PlayerState, now: int) -> Array[String]:
	var gained: Array[String] = []
	for id: String in _items:
		if not state.owns_title(id) and is_met(state, id, now) and state.add_title(id, now):
			gained.append(id)
	return gained
