class_name TeamLeveling
extends RefCounted
## Levels a whole team at once (#898): always the lowest monster next (tie: team order), each level
## at the price it has one by one, up to the level cap or to what Souls and gold pay.

## The step that goes as far as possible.
const MAX := 0
const STEPS: Array[int] = [1, 5, MAX]

var _leveling: Leveling
var _power: TeamPower


func _init(leveling: Leveling, power: TeamPower) -> void:
	_leveling = leveling
	_power = power


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> TeamLeveling:
	return TeamLeveling.new(Leveling.load_from(loader, data_dir),
			TeamInsight.load_from(loader, data_dir).team_power())


## The level no monster of `state` can pass now (weekly or Titan cap, then the Rank).
func cap_of(state: PlayerState, server_cap: int) -> int:
	return _leveling.max_level(_leveling.cap_for(state, server_cap), state.get_storyteller_rank())


## What levelling the owned monsters of `ids` by `step` levels each (MAX: no limit) does:
## {levels: {id: {from, to}}, order: [id of each level paid], count, souls, gold, cap,
## missing: "souls" / "gold" when one of them cut the plan, "" otherwise, power_before, power_after}.
func plan(state: PlayerState, ids: Array, step: int, server_cap: int) -> Dictionary:
	var weekly_cap := _leveling.cap_for(state, server_cap)
	var cap := cap_of(state, server_cap)
	var levels := {}
	for id: String in ids:
		if state.owns(id):
			var level: int = state.get_monster(id)["level"]
			levels[id] = {"from": level, "to": level}
	var order: Array[String] = []
	var souls := 0
	var gold := 0
	var missing := ""
	while true:
		var next := ""
		for id: String in levels:
			var level: int = levels[id]["to"]
			if level >= cap or (step != MAX and level - int(levels[id]["from"]) >= step):
				continue
			if next == "" or level < int(levels[next]["to"]):
				next = id
		if next == "":
			break
		var from: int = levels[next]["to"]
		var souls_cost := _leveling.souls_to_next(from, weekly_cap)
		var gold_cost := _leveling.gold_to_next(from, weekly_cap)
		if souls + souls_cost > state.get_currency("souls"):
			missing = "souls"
			break
		if gold + gold_cost > state.get_currency("gold"):
			missing = "gold"
			break
		souls += souls_cost
		gold += gold_cost
		levels[next]["to"] = from + 1
		order.append(next)
	var units := levels.keys().map(func(id: String) -> Dictionary: return {"monster_id": id})
	var data := state.to_dict()
	for id: String in levels:
		data["monsters"][id]["level"] = levels[id]["to"]
	var after := PlayerState.from_dict(data)
	return {"levels": levels, "order": order, "count": order.size(), "souls": souls, "gold": gold,
			"cap": cap, "missing": missing, "power_before": _power.of(state, units),
			"power_after": _power.of(after, units)}


## Whether `plan` would pay at least one level: only the lowest monster is priced (the dot).
func can_level(state: PlayerState, ids: Array, server_cap: int) -> bool:
	var lowest := cap_of(state, server_cap)
	var found := false
	for id: String in ids:
		if state.owns(id) and int(state.get_monster(id)["level"]) < lowest:
			lowest = state.get_monster(id)["level"]
			found = true
	if not found:
		return false
	var weekly_cap := _leveling.cap_for(state, server_cap)
	return (_leveling.souls_to_next(lowest, weekly_cap) <= state.get_currency("souls")
			and _leveling.gold_to_next(lowest, weekly_cap) <= state.get_currency("gold"))


## Pays every level of `plan` in one save; nothing changes unless the returned list is empty.
func apply(state: PlayerState, plan_: Dictionary, server_cap: int, now: int) -> PackedStringArray:
	return state.level_up_many(plan_["order"], _leveling, server_cap, now)
