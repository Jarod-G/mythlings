class_name ReturnCard
extends RefCounted
## What waited while the player was away (#875): the expeditions, the ripe plants and the chest of
## the day, each with the rules and amounts of its own screen. Shown after `return_card_hours`
## (`economy.csv`).

const HOURS_ID := "return_card_hours"
const MINUTES_ID := "recap_min_minutes"
const SECONDS_PER_HOUR := 3600

var _after := 0
var _recap_after := 0
var _expeditions: Expeditions
var _garden: Garden
var _dailies: Dailies


func _init(loader: DataLoader, economy: Dictionary, expeditions: Expeditions, garden: Garden,
		dailies: Dailies) -> void:
	_expeditions = expeditions
	_garden = garden
	_dailies = dailies
	if not economy.has(HOURS_ID) or economy[HOURS_ID]["value"] <= 0.0:
		loader.errors.append("economy: %s must be above 0" % HOURS_ID)
		return
	_after = roundi(economy[HOURS_ID]["value"] * SECONDS_PER_HOUR)
	if not economy.has(MINUTES_ID) or economy[MINUTES_ID]["value"] <= 0.0:
		loader.errors.append("economy: %s must be above 0" % MINUTES_ID)
		return
	_recap_after = roundi(economy[MINUTES_ID]["value"] * 60.0)


static func load_from(loader: DataLoader, expeditions: Expeditions, dailies: Dailies,
		data_dir: String = DataLoader.DATA_DIR) -> ReturnCard:
	return ReturnCard.new(loader, loader.load_table("economy", data_dir), expeditions,
			Garden.load_from(loader, data_dir), dailies)


## Whether `away` seconds are long enough for a card.
func is_long(away: int) -> bool:
	return _after > 0 and away >= _after


## Whether the expedition recap may open by itself after `away` seconds.
func is_worth_a_recap(away: int) -> bool:
	return away >= _recap_after


## What is ready at `now`: {expeditions (`Expeditions.pending`, {} when nothing), plants
## ({currency: amount}), ripe (how many plants), chest (`Dailies.chest`, {} when not ready)}. {} when nothing is.
func contents(state: PlayerState, catalog: MonsterCatalog, now: int) -> Dictionary:
	var gains := _expeditions.pending(state, catalog, now)
	var found := {
		"expeditions": {} if Expeditions.is_nothing(gains) else gains,
		"plants": {},
		"ripe": 0,
		"chest": _dailies.chest() if _dailies.chest_ready(state) else {},
	}
	var seeds := {}
	for row: Dictionary in _garden.seeds():
		seeds[row["id"]] = row
	for plot: Dictionary in _garden.view(state, now):
		if plot["ready"]:
			var row: Dictionary = seeds[plot["seed"]]
			var currency: String = row["reward_currency"]
			found["plants"][currency] = found["plants"].get(currency, 0) + row["reward"]
			found["ripe"] += 1
	if ["expeditions", "plants", "chest"].all(
			func(part: String) -> bool: return found[part].is_empty()):
		return {}
	return found


## Takes everything ready at `now`. Several changes are made: save them together.
func take(state: PlayerState, catalog: MonsterCatalog, now: int) -> void:
	_expeditions.collect(state, catalog, now)
	var plots := _garden.view(state, now)
	for i in plots.size():
		if plots[i]["ready"]:
			_garden.harvest(state, i, now)
	_dailies.open_chest(state, now)
