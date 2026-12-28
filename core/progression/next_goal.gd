class_name NextGoal
extends RefCounted
## The one goal of the moment shown on Home (#915), the first that applies: a region Titan close by,
## a region Titan to face, a Thread of Fate nearly full, a house about to grow, the next level.
## Thresholds are the `goal_*` rows of `economy.csv`.

const TITAN_NEAR := "titan_near"
const TITAN_READY := "titan_ready"
const THREAD := "thread"
const HOUSE := "house"
const LEVEL := "level"
const THRESHOLDS: Array[String] = ["goal_titan_levels", "goal_thread_percent", "goal_house_ranks"]

var _limits := {}
var _campaign: Campaign
var _leveling: Leveling
var _camps: CampStages
var _capture: CaptureRules
var _catalog: MonsterCatalog


func _init(loader: DataLoader, economy: Dictionary, campaign: Campaign, leveling: Leveling,
		camps: CampStages, capture: CaptureRules, catalog: MonsterCatalog) -> void:
	_campaign = campaign
	_leveling = leveling
	_camps = camps
	_capture = capture
	_catalog = catalog
	for id in THRESHOLDS:
		if not economy.has(id):
			loader.errors.append("economy: missing %s" % id)
		_limits[id] = economy[id]["value"] if economy.has(id) else 0.0


static func load_from(loader: DataLoader, campaign: Campaign, leveling: Leveling,
		catalog: MonsterCatalog, data_dir: String = DataLoader.DATA_DIR) -> NextGoal:
	return NextGoal.new(loader, loader.load_table("economy", data_dir), campaign, leveling,
			CampStages.load_from(loader, data_dir), CaptureRules.load_from(loader, data_dir), catalog)


## {kind, ...} or {} when all is done:
## titan_near {level_id, region, left, cap_bonus (0 when the cap would not move)},
## titan_ready {level_id, region}, thread {monster_id, percent}, house {ranks},
## level {level_id, region, number}.
func of(state: PlayerState, server_cap: int, _now: int) -> Dictionary:
	var titan := _titan(state, server_cap)
	if not titan.is_empty():
		return titan
	var thread := _thread(state)
	if not thread.is_empty():
		return thread
	var next := _camps.next_after(state.get_storyteller_rank())
	if not next.is_empty():
		var ranks: int = next["rank"] - state.get_storyteller_rank()
		if ranks <= _limits["goal_house_ranks"]:
			return {"kind": HOUSE, "ranks": ranks}
	var id := _campaign.current_level(state)
	if id != "" and state.get_level_stars(id) == 0:
		var level := _campaign.level(id)
		return {"kind": LEVEL, "level_id": id, "region": level["region"], "number": level["number"]}
	return {}


func _titan(state: PlayerState, server_cap: int) -> Dictionary:
	for id: String in _campaign.level_ids():
		var region := _leveling.titan_region(id)
		if region == "" or state.get_level_stars(id) > 0:
			continue
		if not _campaign.is_region_open(region, state):
			return {}
		var left := _campaign.levels_left(region, state) - 1
		if left <= 0:
			return {"kind": TITAN_READY, "level_id": id, "region": region}
		if left > _limits["goal_titan_levels"]:
			return {}
		var bonus := 0
		if _leveling.titan_would_raise(state, server_cap):
			bonus = _leveling.titan_cap(_leveling.titans_beaten(state) + 1) \
					- _leveling.cap_for(state, server_cap)
		return {"kind": TITAN_NEAR, "level_id": id, "region": region, "left": left,
				"cap_bonus": bonus}
	return {}


## The unowned monster closest to its guarantee, when close enough.
func _thread(state: PlayerState) -> Dictionary:
	var best := {}
	var threads: Dictionary = state.to_dict()["thread_of_fate"]
	var ids := threads.keys()
	ids.sort()
	for id: String in ids:
		if state.owns(id) or not _catalog.has(id):
			continue
		var percent := floori(100.0 * threads[id] / _capture.guaranteed_at(_catalog.get_def(id).rarity))
		if percent >= _limits["goal_thread_percent"] and percent > best.get("percent", 0):
			best = {"kind": THREAD, "monster_id": id, "percent": mini(percent, 100)}
	return best
