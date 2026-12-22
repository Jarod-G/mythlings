class_name Expeditions
extends RefCounted
## Offline gains (E4-6): the owned monsters that are not in the team are away on expedition and
## bring back XP, gold and essences of their element, for the time since the last collection, up
## to a cap. Rates come from `economy.csv`. The Wind of the Ancients raises the XP and gold (E6-9b).
##
## Units are counted on fixed time marks (one every 3 minutes for 20 XP an hour): a unit is earned
## each time a mark is passed, so collecting often loses nothing.
##
## The caller gives the time (the phone clock in M2, the server in M3). A clock behind the last
## collection counts as no elapsed time.

const SECONDS_PER_HOUR := 3600.0
## economy.csv ids, by field.
const ECONOMY_IDS := {
	"max_hours": "expedition_max_hours",
	"souls_per_hour": "expedition_souls_per_monster_hour",
	"gold_per_hour": "expedition_gold_per_monster_hour",
	"essence_hours": "expedition_essence_hours_per_unit",
}

var max_hours := 0.0
var souls_per_hour := 0.0
var gold_per_hour := 0.0
var essence_hours := 0.0
var _hours_per_cloth := 0.0
## The server's reference rank, 0 while unknown: it drives the Wind of the Ancients.
var reference_rank := 0

var _catch_up: CatchUp  # null without the wind table


## `economy` and `wind` are the DataLoader "economy" and "catchup_wind" tables; without `wind`
## nothing is raised. Missing values go to `loader.errors`.
func _init(loader: DataLoader, economy: Dictionary, wind := {}) -> void:
	if not wind.is_empty():
		_catch_up = CatchUp.new(loader, wind)
	_hours_per_cloth = float(economy.get("expedition_hours_per_cloth", {}).get("value", 0.0))
	for field: String in ECONOMY_IDS:
		var id: String = ECONOMY_IDS[field]
		if economy.has(id):
			set(field, float(economy[id]["value"]))
		else:
			loader.errors.append("economy: missing value \"%s\"" % id)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Expeditions:
	return Expeditions.new(loader, loader.load_table("economy", data_dir),
			loader.load_table("catchup_wind", data_dir))


## The monsters away on expedition: owned and not in the team, sorted.
func bench(state: PlayerState) -> PackedStringArray:
	var in_team := state.get_team().map(func(unit: Dictionary) -> String: return unit["monster_id"])
	var ids := PackedStringArray()
	for id in state.get_monster_ids():
		if not id in in_team:
			ids.append(id)
	return ids


## What collecting at `now` would bring, without changing anything:
## {seconds (counted), xp: {monster_id: int}, gold: int, essences: {element: int}, cloth: int}.
## Zero gains are left out of `xp` and `essences`.
func pending(state: PlayerState, catalog: MonsterCatalog, now: int) -> Dictionary:
	var elapsed := maxi(now - state.get_expeditions_last_collected_at(), 0)
	var seconds := mini(elapsed, roundi(max_hours * SECONDS_PER_HOUR))
	var start := now - seconds
	var gains := {"seconds": seconds, "xp": {}, "gold": 0, "essences": {}, "cloth": 0}
	# Cloth comes with the time away, once someone is on expedition.
	if _hours_per_cloth > 0.0 and not bench(state).is_empty():
		gains["cloth"] = _marks_passed(start, now, 1.0 / (_hours_per_cloth * SECONDS_PER_HOUR))
	var xp := _marks_passed(start, now, souls_per_hour / SECONDS_PER_HOUR)
	var gold := _marks_passed(start, now, gold_per_hour / SECONDS_PER_HOUR)
	var essences := 0
	if essence_hours > 0.0:
		essences = _marks_passed(start, now, 1.0 / (essence_hours * SECONDS_PER_HOUR))
	for id in bench(state):
		if xp > 0:
			gains["xp"][id] = xp
		gains["gold"] += gold
		if essences > 0 and catalog.has(id):
			var element := catalog.get_def(id).element
			gains["essences"][element] = gains["essences"].get(element, 0) + essences
	_raise(state, gains)
	return gains


## Credits the pending gains through the state's own methods and restarts the clock. Returns the
## gains. Several changes are made: save them together (`GameSave.batch`).
func collect(state: PlayerState, catalog: MonsterCatalog, now: int) -> Dictionary:
	var gains := pending(state, catalog, now)
	if gains["seconds"] == 0:
		return gains
	for id: String in gains["xp"]:
		state.add_souls(gains["xp"][id], now)
	state.add_currency("gold", gains["gold"], now)
	state.add_currency("cloth", gains["cloth"], now)
	for element: String in gains["essences"]:
		state.add_essence(element, gains["essences"][element], now)
	state.mark_expeditions_collected(now)
	return gains


## The wind on the XP of each monster and on the gold total.
func _raise(state: PlayerState, gains: Dictionary) -> void:
	if _catch_up == null:
		return
	var rank := state.get_storyteller_rank()
	gains["gold"] = _catch_up.boost(gains["gold"], rank, reference_rank)
	for id: String in gains["xp"]:
		gains["xp"][id] = _catch_up.boost(gains["xp"][id], rank, reference_rank)


static func is_nothing(gains: Dictionary) -> bool:
	return gains["gold"] == 0 and gains["xp"].is_empty() and gains["essences"].is_empty() \
			and gains.get("cloth", 0) == 0


## Time marks in (start, end] for a rate of `per_second` units: floor(end × rate) − floor(start ×
## rate).
static func _marks_passed(start: int, end: int, per_second: float) -> int:
	return floori(end * per_second) - floori(start * per_second)
