class_name Friendship
extends RefCounted
## Friendship of a monster (#860, C3 §14): points from the fights it takes part in and from a daily
## petting, hearts at the thresholds of `friendship.csv` (C2 §8). It never gives power.

const OWN_TABLES: Array[String] = ["friendship"]
const HEARTS := 5

var _values := {}  # id -> int
var _thresholds: Array[int] = []  # points needed by heart 1 to HEARTS
var _opens: Array[String] = []


## `tables` holds the DataLoader tables OWN_TABLES. Missing values go to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var rows: Dictionary = tables.get("friendship", {})
	for id: String in ["fight_won", "fight_lost", "petting", "daily_fight_cap"]:
		_values[id] = int(rows.get(id, {}).get("value", 0))
		if _values[id] <= 0:
			loader.errors.append("friendship: missing value \"%s\"" % id)
	var last := 0
	for heart in range(1, HEARTS + 1):
		var row: Dictionary = rows.get("heart_%d" % heart, {})
		var value := int(row.get("value", 0))
		if value <= last:
			loader.errors.append("friendship: \"heart_%d\" must be above the heart before" % heart)
		last = value
		_thresholds.append(value)
		_opens.append(row.get("opens", ""))


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Friendship:
	return Friendship.new(loader, {"friendship": loader.load_table("friendship", data_dir)})


## Hearts reached by monster `id`, 0 to HEARTS.
func hearts(state: PlayerState, id: String) -> int:
	return _hearts_of(_points(state.get_friendship(), id))


## {points, current, next}: the thresholds around the points; `next` is 0 at full hearts.
func progress(state: PlayerState, id: String) -> Dictionary:
	var points := _points(state.get_friendship(), id)
	var reached := _hearts_of(points)
	return {"points": points, "current": 0 if reached == 0 else _thresholds[reached - 1],
			"next": 0 if reached == HEARTS else _thresholds[reached]}


## What the hearts of monster `id` opened (the `opens` ids), first heart first.
func opened(state: PlayerState, id: String) -> PackedStringArray:
	var result := PackedStringArray()
	for i in hearts(state, id):
		if _opens[i] != "":
			result.append(_opens[i])
	return result


## True when the story page of monster `id` is open and was not read yet.
func has_new_page(state: PlayerState, id: String) -> bool:
	return "page" in opened(state, id) and not id in state.get_friendship()["pages_read"]


## Gives each owned monster of `team_ids` the points of `count` fights, won or lost, up to the
## daily cap. Returns the hearts gained: [{monster_id, heart, opens}].
func after_fight(state: PlayerState, team_ids: Array, won: bool, count: int,
		now: int) -> Array:
	var gain: int = _values["fight_won" if won else "fight_lost"] * maxi(count, 0)
	var friendship := _today(state, now)
	var gained := []
	for id: String in team_ids:
		if not state.owns(id):
			continue
		var today := int(friendship["fight_points"].get(id, 0))
		var points := mini(gain, _values["daily_fight_cap"] - today)
		if points <= 0:
			continue
		friendship["fight_points"][id] = today + points
		gained.append_array(_add(friendship, id, points))
	state.save_friendship(friendship, now)
	return gained


## `after_fight` for the team of a C1 `input` and the outcome of its `combat_log`.
func after_log(state: PlayerState, input: Dictionary, combat_log: Dictionary, now: int) -> Array:
	var ids: Array = input["teams"]["player"].map(
			func(unit: Dictionary) -> String: return str(unit.get("monster_id", "")))
	var won: bool = combat_log["events"][-1].get("winner", "") == "player"
	return after_fight(state, ids, won, 1, now)


## The petting of the day of an owned monster: its points outside the cap, nothing on later ones.
## Returns the hearts gained, as `after_fight`.
func pet(state: PlayerState, id: String, now: int) -> Array:
	var friendship := _today(state, now)
	if not state.owns(id) or id in friendship["petted"]:
		return []
	friendship["petted"].append(id)
	var gained := _add(friendship, id, _values["petting"])
	state.save_friendship(friendship, now)
	return gained


## True while the petting of the day of monster `id` still gives points.
func can_pet(state: PlayerState, id: String, now: int) -> bool:
	return state.owns(id) and not id in _today(state, now)["petted"]


func petting_points() -> int:
	return _values["petting"]


## What the next heart of monster `id` opens, "" at full hearts.
func next_opens(state: PlayerState, id: String) -> String:
	var reached := hearts(state, id)
	return "" if reached == HEARTS else _opens[reached]


## The gain to tell out of `gained` (as `after_fight` returns it): {monster_id, heart, others},
## the highest heart first and the number of other monsters; {} without a gain.
static func best_of(gained: Array) -> Dictionary:
	var best := {}
	var ids := {}
	for entry: Dictionary in gained:
		ids[entry["monster_id"]] = true
		if best.is_empty() or entry["heart"] > best["heart"]:
			best = entry
	if best.is_empty():
		return {}
	return {"monster_id": best["monster_id"], "heart": best["heart"], "others": ids.size() - 1}


## Records that the story page of monster `id` was read.
func read_page(state: PlayerState, id: String, now: int) -> void:
	var friendship := state.get_friendship()
	if "page" in opened(state, id) and not id in friendship["pages_read"]:
		friendship["pages_read"].append(id)
		state.save_friendship(friendship, now)


## The friendship of `state` moved to the game day of `now`; an earlier day keeps the stored one.
func _today(state: PlayerState, now: int) -> Dictionary:
	var friendship := state.get_friendship()
	var day := GameDay.of(now)
	if day > friendship["day"]:
		friendship["day"] = day
		friendship["fight_points"] = {}
		friendship["petted"] = []
	return friendship


func _add(friendship: Dictionary, id: String, points: int) -> Array:
	var before := _points(friendship, id)
	friendship["points"][id] = before + points
	var gained := []
	for heart in range(_hearts_of(before), _hearts_of(before + points)):
		gained.append({"monster_id": id, "heart": heart + 1, "opens": _opens[heart]})
	return gained


func _hearts_of(points: int) -> int:
	return _thresholds.filter(func(needed: int) -> bool: return points >= needed).size()


static func _points(friendship: Dictionary, id: String) -> int:
	return int(friendship["points"].get(id, 0))
