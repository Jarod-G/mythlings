class_name StorytellerGear
extends RefCounted
## The Storyteller gear (E16, GDD "Storyteller gear"): craft, fusion, forge, recycle, equip, look and
## the bonus of the worn items (contract C1 v6). Every number comes from the gear CSVs. An action
## returns its errors and changes nothing unless the list is empty.

const BASE_LOOK := "default"
## Unique stats given as points; the others are shares, sent in per mille.
const FLAT_EFFECTS: Array[String] = ["start_energy"]

var _models: Dictionary
var _rarities: Dictionary
var _stats: Dictionary
var _forge := {}
var _recipes: Dictionary
var _recycle: Dictionary
var _collection: Dictionary


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> StorytellerGear:
	var rules := StorytellerGear.new()
	rules._models = loader.load_table("storyteller_gear", data_dir)
	rules._rarities = loader.load_table("gear_rarities", data_dir)
	rules._stats = loader.load_table("gear_stats", data_dir)
	for row: Dictionary in loader.load_table("gear_forge", data_dir).values():
		rules._forge[row["level"]] = row
	rules._recipes = loader.load_table("gear_recipes", data_dir)
	rules._recycle = loader.load_table("gear_recycle", data_dir)
	rules._collection = loader.load_table("gear_collection", data_dir)
	return rules


func models() -> PackedStringArray:
	return PackedStringArray(_models.keys())


## "" for an unknown model.
func slot_of(model: String) -> String:
	return _models.get(model, {}).get("slot", "")


## The rarity a fusion of `rarity` makes, "" at the top.
func next_rarity(rarity: String) -> String:
	var at := PlayerState.GEAR_RARITIES.find(rarity)
	if at < 0 or at + 1 >= PlayerState.GEAR_RARITIES.size():
		return ""
	return PlayerState.GEAR_RARITIES[at + 1]


func fusion_count(rarity: String) -> int:
	return _rarities.get(rarity, {}).get("fusion_count", 0)


## {gold, cloth, mist_thread}, {} for an unknown model.
func recipe(model: String) -> Dictionary:
	return _costs(_recipes.get(model, {}), ["gold", "cloth", "mist_thread"])


## {gold, cloth} to forge to `level`, {} past the last level.
func forge_cost(level: int) -> Dictionary:
	return _costs(_forge.get(level, {}), ["gold", "cloth"])


## The forge levels giving a bonus on top, in order.
func milestone_levels() -> Array:
	return _forge.keys().filter(
			func(level: int) -> bool: return _forge[level]["milestone_bonus"] > 0.0)


## {cloth, mist_thread, look} of the first craft or fusion of an item of `rarity`.
func collection_reward(rarity: String) -> Dictionary:
	return _costs(_collection.get(rarity, {}), ["cloth", "mist_thread", "look"])


## {gold, cloth, mist_thread} a recycled item gives: its materials, and its forge gold back.
func recycle_value(rarity: String, plus: int) -> Dictionary:
	var value := _costs(_recycle.get(rarity, {}), ["cloth", "mist_thread"])
	if not value.is_empty():
		value["gold"] = _forge_gold(plus)
	return value


func craft(state: PlayerState, model: String, now: int) -> PackedStringArray:
	if not _models.has(model):
		return PackedStringArray(["unknown gear model \"%s\"" % model])
	var errors := _missing(state, recipe(model))
	if errors.is_empty():
		state.batch(func() -> void:
			_pay(state, recipe(model), now)
			state.change_gear(model, PlayerState.GEAR_RARITIES[0], 0, 1, now)
			_collect(state, model, PlayerState.GEAR_RARITIES[0], now))
	return errors


## Fuses `fusion_count` unworn items into one of the next rarity: the highest forge level (kept)
## with the lowest ones, whose forge gold is refunded.
func fuse(state: PlayerState, model: String, rarity: String, now: int) -> PackedStringArray:
	if next_rarity(rarity) == "" or not _models.has(model):
		return PackedStringArray(["\"%s\" %s cannot be fused" % [model, rarity]])
	var used := _fused_levels(state, model, rarity)
	if used.is_empty():
		return PackedStringArray(["not enough unworn \"%s\" %s" % [model, rarity]])
	state.batch(func() -> void:
		var refund := 0
		for i in used.size():
			state.change_gear(model, rarity, used[i], -1, now)
			if i > 0:
				refund += _forge_gold(used[i])
		if refund > 0:
			state.add_currency("gold", refund, now)
		state.change_gear(model, next_rarity(rarity), used[0], 1, now)
		_collect(state, model, next_rarity(rarity), now))
	return PackedStringArray()


## "Fusionner tout": every fusion possible, rarity after rarity. The number made.
func fuse_all(state: PlayerState, now: int) -> int:
	var made := [0]
	state.batch(func() -> void:
		for rarity in PlayerState.GEAR_RARITIES:
			for model: String in _models:
				while fuse(state, model, rarity, now).is_empty():
					made[0] += 1)
	return made[0]


## Forges one item of the stack by one level; the worn one first.
func forge(state: PlayerState, model: String, rarity: String, plus: int,
		now: int) -> PackedStringArray:
	if state.get_gear_count(model, rarity, plus) == 0:
		return PackedStringArray(["no such item"])
	var cost := forge_cost(plus + 1)
	if cost.is_empty():
		return PackedStringArray(["already at the highest forge level"])
	var errors := _missing(state, cost)
	if errors.is_empty():
		var slot := slot_of(model)
		var worn: bool = state.get_equipped().get(slot) == PlayerState.gear_key(model, rarity, plus)
		state.batch(func() -> void:
			_pay(state, cost, now)
			if worn:
				state.set_equipped(slot, "", now)
			state.change_gear(model, rarity, plus, -1, now)
			state.change_gear(model, rarity, plus + 1, 1, now)
			if worn:
				state.set_equipped(slot, PlayerState.gear_key(model, rarity, plus + 1), now))
	return errors


func recycle(state: PlayerState, model: String, rarity: String, plus: int,
		now: int) -> PackedStringArray:
	if state.get_gear_available(model, rarity, plus) == 0:
		return PackedStringArray(["no unworn item to recycle"])
	state.batch(func() -> void:
		state.change_gear(model, rarity, plus, -1, now)
		var value := recycle_value(rarity, plus)
		for currency: String in value:
			if value[currency] > 0:
				state.add_currency(currency, value[currency], now))
	return PackedStringArray()


## Wears the item in the slot of its model, instead of the one there.
func equip(state: PlayerState, model: String, rarity: String, plus: int,
		now: int) -> PackedStringArray:
	if not _models.has(model) or state.get_gear_count(model, rarity, plus) == 0:
		return PackedStringArray(["no such item"])
	state.set_equipped(slot_of(model), PlayerState.gear_key(model, rarity, plus), now)
	return PackedStringArray()


func unequip(state: PlayerState, slot: String, now: int) -> PackedStringArray:
	if state.get_equipped().get(slot) == null:
		return PackedStringArray(["nothing worn in \"%s\"" % slot])
	state.set_equipped(slot, "", now)
	return PackedStringArray()


## The looks the player may choose: the base one and those of the collection rewards.
func looks(state: PlayerState) -> PackedStringArray:
	var result := PackedStringArray([BASE_LOOK])
	for pair: String in state.get_gear_collection():
		var look: String = _collection.get(pair.get_slice(":", 1), {}).get("look", "")
		if look != "" and not look in result:
			result.append(look)
	return result


func set_appearance(state: PlayerState, look: String, now: int) -> PackedStringArray:
	if not look in looks(state):
		return PackedStringArray(["look \"%s\" is not unlocked" % look])
	state.set_appearance(look, now)
	return PackedStringArray()


## The bonus of the worn items in the shape of C1 v6, {} when nothing is worn. `equipped` is
## slot -> item key or null.
func bonus(equipped: Dictionary) -> Dictionary:
	var main := {}
	var unique := []
	var milestones := []
	for slot: String in PlayerState.GEAR_SLOTS:
		if equipped.get(slot) == null:
			continue
		var parts: PackedStringArray = str(equipped[slot]).split(":")
		if parts.size() != 3 or not _models.has(parts[0]) or not _rarities.has(parts[1]):
			continue
		var model: Dictionary = _models[parts[0]]
		var rarity: Dictionary = _rarities[parts[1]]
		var plus := int(parts[2])
		var share: float = rarity["main_base"] + rarity["forge_step"] * plus
		for level in range(1, plus + 1):
			var extra: float = _forge.get(level, {}).get("milestone_bonus", 0.0)
			if extra > 0.0:
				share += extra
				milestones.append({"slot": slot, "level": level})
		# Two items with the same main stat add up.
		var stat: String = model["main_stat"]
		main[stat] = main.get(stat, 0) + roundi(share * _stats[stat]["scale"] * 1000.0)
		var effect: String = model["unique_stat"]
		var value: float = model[parts[1]]
		unique.append({"effect": effect,
				"value": roundi(value if effect in FLAT_EFFECTS else value * 1000.0)})
	if main.is_empty():
		return {}
	return {"main": main, "unique": unique, "milestones": milestones}


## The rarity of the aura around the Storyteller: the lowest rarity of the five worn items, "" when
## a slot is empty or that lowest is Common. Cosmetic only (E16 polish).
func aura_rarity(equipped: Dictionary) -> String:
	var lowest := -1
	for slot: String in PlayerState.GEAR_SLOTS:
		if equipped.get(slot) == null:
			return ""
		var parts: PackedStringArray = str(equipped[slot]).split(":")
		var rank := PlayerState.GEAR_RARITIES.find(parts[1]) if parts.size() == 3 else -1
		if rank < 0:
			return ""
		lowest = rank if lowest < 0 else mini(lowest, rank)
	return "" if lowest <= 0 else PlayerState.GEAR_RARITIES[lowest]


## What the item `key` does worn alone: {effect, value, stat, main}, its own effect and its main
## stat. Shares in per mille, flat effects in points. {} for an unknown item.
func item_parts(key: String) -> Dictionary:
	var parts := key.split(":")
	if parts.size() != 3 or not _models.has(parts[0]):
		return {}
	var of := bonus({slot_of(parts[0]): key})
	if of.is_empty():
		return {}
	var stat: String = of["main"].keys()[0]
	return {"effect": of["unique"][0]["effect"], "value": of["unique"][0]["value"],
			"stat": stat, "main": of["main"][stat]}


## {stat: value} of the item `key` worn alone: shares in per mille, flat effects in points.
func item_stats(key: String) -> Dictionary:
	var parts := key.split(":")
	if parts.size() != 3 or not _models.has(parts[0]):
		return {}
	return item_stats_of(bonus({slot_of(parts[0]): key}))


## {stat: value} of a C1 v6 bonus.
func item_stats_of(of: Dictionary) -> Dictionary:
	var stats: Dictionary = of.get("main", {}).duplicate()
	for entry: Dictionary in of.get("unique", []):
		stats[entry["effect"]] = stats.get(entry["effect"], 0) + entry["value"]
	return stats


## What `action` ({action, model, rarity, plus, slot}) would change, tried on a copy of `state`:
## {errors, before, after (bonuses), power_delta (saved team), made (key of that item, "")}. The item a craft, fusion or forge
## makes is compared as if worn.
func preview(state: PlayerState, action: Dictionary, power: TeamPower, now: int) -> Dictionary:
	var copy := PlayerState.from_dict(state.to_dict())
	var model: String = action.get("model", "")
	var rarity: String = action.get("rarity", "")
	var plus: int = action.get("plus", 0)
	var errors := PackedStringArray()
	var made := []
	match action.get("action", ""):
		"craft":
			errors = craft(copy, model, now)
			made = [PlayerState.GEAR_RARITIES[0], 0]
		"fuse":
			var used := _fused_levels(copy, model, rarity)
			errors = fuse(copy, model, rarity, now)
			made = [next_rarity(rarity), used[0] if not used.is_empty() else 0]
		"forge":
			errors = forge(copy, model, rarity, plus, now)
			made = [rarity, plus + 1]
		"recycle":
			errors = recycle(copy, model, rarity, plus, now)
		"equip":
			errors = equip(copy, model, rarity, plus, now)
		"unequip":
			errors = unequip(copy, action.get("slot", ""), now)
		_:
			errors.append("unknown action")
	if errors.is_empty() and not made.is_empty():
		equip(copy, model, made[0], made[1], now)
	var before := bonus(state.get_equipped())
	var after := bonus(copy.get_equipped())
	var team := state.get_team()
	return {"errors": errors, "before": before, "after": after,
			"power_delta": power.of(state, team, after) - power.of(state, team, before),
			"made": "" if made.is_empty() or not errors.is_empty() \
					else PlayerState.gear_key(model, made[0], made[1])}


## The forge levels a fusion would use, the kept one first; empty when there are not enough.
func _fused_levels(state: PlayerState, model: String, rarity: String) -> Array[int]:
	var levels: Array[int] = []
	for plus in PlayerState.GEAR_PLUS_MAX + 1:
		for i in state.get_gear_available(model, rarity, plus):
			levels.append(plus)
	var used: Array[int] = []
	var needed := fusion_count(rarity)
	if needed < 1 or levels.size() < needed:
		return used
	used.append(levels.pop_back())
	used.append_array(levels.slice(0, needed - 1))
	return used


func _collect(state: PlayerState, model: String, rarity: String, now: int) -> void:
	if not state.record_gear_collection("%s:%s" % [model, rarity], now):
		return
	for currency: String in ["cloth", "mist_thread"]:
		var amount: int = _collection.get(rarity, {}).get(currency, 0)
		if amount > 0:
			state.add_currency(currency, amount, now)


func _forge_gold(plus: int) -> int:
	var total := 0
	for level in range(1, plus + 1):
		total += _forge.get(level, {}).get("gold", 0)
	return total


static func _costs(row: Dictionary, currencies: Array) -> Dictionary:
	var result := {}
	if not row.is_empty():
		for currency: String in currencies:
			result[currency] = row[currency]
	return result


static func _missing(state: PlayerState, cost: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	for currency: String in cost:
		if state.get_currency(currency) < cost[currency]:
			errors.append("not enough %s" % currency)
	return errors


static func _pay(state: PlayerState, cost: Dictionary, now: int) -> void:
	for currency: String in cost:
		if cost[currency] > 0:
			state.spend_currency(currency, cost[currency], now)
