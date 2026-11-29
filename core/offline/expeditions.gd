class_name Expeditions
extends RefCounted
## Offline gains (E4-6): the owned monsters that are not in the team are away on expedition and
## bring back XP, gold and essences of their element, in proportion to the time since the last
## collection, up to a cap. Rates come from `economy.csv`.
##
## The caller gives the time (the phone clock in M2, the server in M3). A clock behind the last
## collection counts as no elapsed time.

const SECONDS_PER_HOUR := 3600.0
## economy.csv ids, by field.
const ECONOMY_IDS := {
	"max_hours": "expedition_max_hours",
	"xp_per_hour": "expedition_xp_per_monster_hour",
	"gold_per_hour": "expedition_gold_per_monster_hour",
	"essence_hours": "expedition_essence_hours_per_unit",
}

var max_hours := 0.0
var xp_per_hour := 0.0
var gold_per_hour := 0.0
var essence_hours := 0.0


## `economy` is the DataLoader "economy" table. Missing values go to `loader.errors`.
func _init(loader: DataLoader, economy: Dictionary) -> void:
	for field: String in ECONOMY_IDS:
		var id: String = ECONOMY_IDS[field]
		if economy.has(id):
			set(field, float(economy[id]["value"]))
		else:
			loader.errors.append("economy: missing value \"%s\"" % id)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Expeditions:
	return Expeditions.new(loader, loader.load_table("economy", data_dir))


## The monsters away on expedition: owned and not in the team, sorted.
func bench(state: PlayerState) -> PackedStringArray:
	var in_team := state.get_team().map(func(unit: Dictionary) -> String: return unit["monster_id"])
	var ids := PackedStringArray()
	for id in state.get_monster_ids():
		if not id in in_team:
			ids.append(id)
	return ids


## What collecting at `now` would bring, without changing anything:
## {seconds (counted), xp: {monster_id: int}, gold: int, essences: {element: int}}.
## Zero gains are left out of `xp` and `essences`. Each monster's units are rounded down.
func pending(state: PlayerState, catalog: MonsterCatalog, now: int) -> Dictionary:
	var elapsed := maxi(now - state.get_expeditions_last_collected_at(), 0)
	var seconds := mini(elapsed, roundi(max_hours * SECONDS_PER_HOUR))
	var gains := {"seconds": seconds, "xp": {}, "gold": 0, "essences": {}}
	var xp := floori(xp_per_hour * seconds / SECONDS_PER_HOUR)
	var gold := floori(gold_per_hour * seconds / SECONDS_PER_HOUR)
	var essences := 0
	if essence_hours > 0.0:
		essences = floori(seconds / (essence_hours * SECONDS_PER_HOUR))
	for id in bench(state):
		if xp > 0:
			gains["xp"][id] = xp
		gains["gold"] += gold
		if essences > 0 and catalog.has(id):
			var element := catalog.get_def(id).element
			gains["essences"][element] = gains["essences"].get(element, 0) + essences
	return gains


## Credits the pending gains through the state's own methods and restarts the clock. Returns the
## gains. When nothing is due yet the clock keeps running, except with an empty bench.
## Several changes are made: save them together (`GameSave.batch`).
func collect(state: PlayerState, catalog: MonsterCatalog, now: int) -> Dictionary:
	var gains := pending(state, catalog, now)
	if gains["seconds"] == 0 or (is_nothing(gains) and not bench(state).is_empty()):
		return gains
	for id: String in gains["xp"]:
		state.add_monster_xp(id, gains["xp"][id], now)
	state.add_currency("gold", gains["gold"], now)
	for element: String in gains["essences"]:
		state.add_essence(element, gains["essences"][element], now)
	state.mark_expeditions_collected(now)
	return gains


static func is_nothing(gains: Dictionary) -> bool:
	return gains["gold"] == 0 and gains["xp"].is_empty() and gains["essences"].is_empty()
