class_name CampVisitor
extends RefCounted
## The visitor at the camp (#872): about one game day in `camp_visitor_days` (`economy.csv`), a
## monster the player does not own, found in a region already open, waits at the edge of the wood.
## It comes from the day and the player alone. Once caught that day it says thanks, once.

const DAYS_ID := "camp_visitor_days"

var _days := 1
var _campaign: Campaign


## `economy` is the DataLoader "economy" table.
func _init(loader: DataLoader, economy: Dictionary, campaign: Campaign) -> void:
	_campaign = campaign
	if not economy.has(DAYS_ID) or economy[DAYS_ID]["value"] < 1.0:
		loader.errors.append("economy: %s must be at least 1" % DAYS_ID)
		return
	_days = int(economy[DAYS_ID]["value"])


static func load_from(loader: DataLoader, campaign: Campaign,
		data_dir: String = DataLoader.DATA_DIR) -> CampVisitor:
	return CampVisitor.new(loader, loader.load_table("economy", data_dir), campaign)


## The monsters that can come, each with the first open region giving it: {monster id: region}.
func candidates(state: PlayerState) -> Dictionary:
	var owned := state.get_monster_ids()
	var found := {}
	for level_id in _campaign.level_ids():
		var level := _campaign.level(level_id)
		if not _campaign.is_region_open(level["region"], state):
			continue
		for id: String in level["captures"]:
			if not found.has(id) and not id in owned:
				found[id] = level["region"]
	return found


## Who comes on `day` (`GameDay.of`) for `player_id`, "" on a day without a visit.
func pick(day: String, player_id: String, state: PlayerState) -> String:
	var rng := Rng.new(hash("camp_visitor|%s|%s" % [day, player_id]))
	if rng.int_range(1, _days) != 1:
		return ""
	var ids := candidates(state).keys()
	ids.sort()
	return rng.pick(ids) if not ids.is_empty() else ""


## What the camp shows on `day`: {} for nothing, {"id", "region"} for a visitor, {"thanks": id}
## the one time after it was caught. `record` is {day, id, done}, kept by the caller: it holds the
## visitor of the day, so that a catch never brings a second one. Changes `record` when needed.
func visit(day: String, player_id: String, state: PlayerState, record: Dictionary) -> Dictionary:
	if record.get("day", "") != day:
		var picked := pick(day, player_id, state)
		if picked == "":
			return {}
		record.merge({"day": day, "id": picked, "done": false}, true)
	if record["done"]:
		return {}
	var id: String = record["id"]
	if id in state.get_monster_ids():
		record["done"] = true
		return {"thanks": id}
	var places := candidates(state)
	return {"id": id, "region": places[id]} if places.has(id) else {}
