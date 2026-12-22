class_name RareHunt
extends RefCounted
## The weekly hunt for rare colours (#793): one monster a week, among those a campaign level gives,
## has `rare_hunt_multiplier` times the chance to show its rare colours. It comes from the date
## alone, the same for every player, and each monster has its turn before any comes back.

const MULTIPLIER_ID := "rare_hunt_multiplier"
const DAY_SECONDS := 86400
## 1970-01-01 is a Thursday: days to add so that weeks start on Monday.
const MONDAY_SHIFT := 3

var _monsters: Array[String] = []
var _multiplier := 1.0


## `levels` and `economy` are the DataLoader "campaign_levels" and "economy" tables.
func _init(loader: DataLoader, levels: Dictionary, economy: Dictionary) -> void:
	for row: Dictionary in levels.values():
		for id: String in str(row.get("captures", "")).split(";", false):
			if not id in _monsters:
				_monsters.append(id)
	_monsters.sort()
	if not economy.has(MULTIPLIER_ID) or economy[MULTIPLIER_ID]["value"] < 1.0:
		loader.errors.append("economy: %s must be at least 1" % MULTIPLIER_ID)
		return
	_multiplier = economy[MULTIPLIER_ID]["value"]


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> RareHunt:
	return RareHunt.new(loader, loader.load_table("campaign_levels", data_dir),
			loader.load_table("economy", data_dir))


## The monsters that take turns.
func monster_ids() -> Array[String]:
	return _monsters.duplicate()


func multiplier() -> float:
	return _multiplier


## The game week of the Unix time `now`, counted from 1970.
static func week_of(now: int) -> int:
	var day := Time.get_unix_time_from_datetime_string(GameDay.of(now)) / DAY_SECONDS
	return floori((day + MONDAY_SHIFT) / 7.0)


## The monster hunted at `now`, "" when no level gives any.
func monster_of(now: int) -> String:
	if _monsters.is_empty():
		return ""
	var week := week_of(now)
	var count := _monsters.size()
	return _round(floori(week / float(count)))[posmod(week, count)]


## Where `monster_id` can be hunted: {level_id (the furthest open level giving it, "" when none is
## open), region (of that level, else of the first one giving it)}.
static func place_of(monster_id: String, campaign: Campaign, state: PlayerState) -> Dictionary:
	var result := {"level_id": "", "region": ""}
	for id in campaign.level_ids():
		var level := campaign.level(id)
		if not monster_id in level["captures"]:
			continue
		if campaign.is_unlocked(id, state):
			result = {"level_id": id, "region": level["region"]}
		elif result["region"] == "":
			result["region"] = level["region"]
	return result


## The order of one round of every monster. A round never opens with the one that closed the last.
func _round(number: int) -> Array[String]:
	var order := _shuffled(number)
	if order.size() > 2 and order[0] == _shuffled(number - 1).back():
		order[0] = order[1]
		order[1] = _shuffled(number)[0]
	return order


func _shuffled(number: int) -> Array[String]:
	var order := _monsters.duplicate()
	Rng.new(hash("rare_hunt|%d" % number)).shuffle(order)
	return order
