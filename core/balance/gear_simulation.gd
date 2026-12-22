class_name GearSimulation
extends RefCounted
## The Storyteller gear part of a simulated day (E16-8): the materials of the modes the economy
## simulator does not play (assumed incomes, `balance.csv` `sim_*`), then craft, fusion and forge
## through the real rules. Slots rise together: the lowest one is crafted until it ranks up.

## balance.csv ids, by field.
const SETTING_IDS := {
	"well_first_day": "sim_well_floors_first_day",
	"well_per_day": "sim_well_floors_per_day",
}
## Titan rank a simulated player is assumed to hold each week.
const TITAN_RANK := "percent_25"
## Rarity reached -> day field of the report; "maxed" is every slot Mythic +10.
const MILESTONES := {"rare": "rare_day", "epic": "epic_day", "legendary": "legendary_day",
		"mythic": "mythic_day"}

var well_first_day := 0.0
var well_per_day := 0.0

var _rules: StorytellerGear
var _floors := 0
var _economy := {}
var _titan_thread := 0
var _models := {}  # slot -> model crafted


func _init(loader: DataLoader, tables: Dictionary) -> void:
	_rules = StorytellerGear.load_from(loader)
	_floors = tables.get("well_floors", {}).size()
	for id: String in tables.get("economy", {}):
		_economy[id] = tables["economy"][id]["value"]
	_titan_thread = tables.get("titan_ranks", {}).get(TITAN_RANK, {}).get("mist_thread", 0)
	for model: String in _rules.models():
		if not _models.has(_rules.slot_of(model)):
			_models[_rules.slot_of(model)] = model
	for field: String in SETTING_IDS:
		var id: String = SETTING_IDS[field]
		if tables.get("balance", {}).has(id):
			set(field, float(tables["balance"][id]["value"]))
		else:
			loader.errors.append("balance: missing value \"%s\"" % id)


## Materials of day `day` (from 1): campaign wins (`first_wins` levels won for the first time),
## the day's quests and Echo attempts, the Well floors and the weekly Titan rank.
func earn(state: PlayerState, day: int, wins: int, first_wins: int, now: int) -> void:
	var cloth: float = first_wins * _economy["cloth_campaign_first_win"] \
			+ wins * _economy["cloth_campaign_win"] \
			+ _economy["daily_quest_count"] * _economy["cloth_quest"] \
			+ _economy["quest_chest_cloth"]
	var thread: float = _economy["echo_daily_attempts"] * _economy["mist_thread_echo_attempt"]
	var from := _floors_after(day - 1)
	var to := _floors_after(day)
	thread += (to - from) * _economy["mist_thread_well_floor"] \
			+ (to / Well.GUARDIAN_EVERY - from / Well.GUARDIAN_EVERY) \
			* _economy["mist_thread_well_guardian"]
	if day % 7 == 0:
		thread += _titan_thread
	state.add_currency("cloth", int(cloth), now)
	state.add_currency("mist_thread", int(thread), now)


## Crafts, fuses, wears the best and forges with what the player holds.
func spend(state: PlayerState, now: int) -> void:
	while true:
		var slot := _lowest_slot(state)
		if slot == "" or not _rules.craft(state, _models[slot], now).is_empty():
			break
		_rules.fuse_all(state, now)
	_wear_best(state, now)
	_forge(state, now)


## The rarity fields of `MILESTONES` and "maxed_day" reached on `day`, written in `row`.
func note_milestones(state: PlayerState, day: int, row: Dictionary) -> void:
	for pair: String in state.get_gear_collection():
		var field: String = MILESTONES.get(pair.get_slice(":", 1), "")
		if field != "" and row[field] == 0:
			row[field] = day
	if row["maxed_day"] == 0 and is_maxed(state):
		row["maxed_day"] = day


func is_maxed(state: PlayerState) -> bool:
	var equipped := state.get_equipped()
	return _models.keys().all(func(slot: String) -> bool:
		return equipped.get(slot) == PlayerState.gear_key(_models[slot],
				PlayerState.GEAR_RARITIES.back(), PlayerState.GEAR_PLUS_MAX))


## The slot whose best item is the lowest, "" when every slot is at the last rarity.
func _lowest_slot(state: PlayerState) -> String:
	var best := ""
	var lowest := PlayerState.GEAR_RARITIES.size() - 1
	for slot: String in _models:
		var rank := -1
		for item: Dictionary in state.get_gear():
			if item["model"] == _models[slot]:
				rank = maxi(rank, PlayerState.GEAR_RARITIES.find(item["rarity"]))
		if rank < lowest:
			best = slot
			lowest = rank
	return best


func _wear_best(state: PlayerState, now: int) -> void:
	for slot: String in _models:
		var best: Array = []
		for item: Dictionary in state.get_gear():
			if item["model"] != _models[slot]:
				continue
			var key := [PlayerState.GEAR_RARITIES.find(item["rarity"]), item["plus"]]
			if best.is_empty() or key > best[0]:
				best = [key, item]
		if not best.is_empty():
			_rules.equip(state, _models[slot], best[1]["rarity"], best[1]["plus"], now)


## One level at a time on the least forged worn item.
func _forge(state: PlayerState, now: int) -> void:
	while true:
		var lowest: PackedStringArray = []
		for key: Variant in state.get_equipped().values():
			if key == null:
				continue
			var parts: PackedStringArray = str(key).split(":")
			if lowest.is_empty() or int(parts[2]) < int(lowest[2]):
				lowest = parts
		if lowest.is_empty() or not _rules.forge(state, lowest[0], lowest[1], int(lowest[2]),
				now).is_empty():
			return


func _floors_after(day: int) -> int:
	if day <= 0:
		return 0
	return mini(_floors, int(well_first_day + (day - 1) * well_per_day))
