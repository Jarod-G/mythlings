class_name Talents
extends RefCounted
## Talents (E4-7, GDD §6): 3 tiers, 1 choice out of 3 per tier. The options come from `talents.csv`
## (per role), the unlock level and essence price of each tier from `talent_tiers.csv`. PlayerState
## stores the choice (`choose_talent`); `boosted` and `combat_effects` are what it does in a fight.
##
## An `effect` is a stat of Upgrades.RELIC_STATS (`value` = share of the stat) or one of the unit
## bonuses of Lineages listed below. No single value may exceed `talent_bonus_cap` (balance.csv):
## a share directly, start energy as a share of `energy_max`; flags are always 1.

const UNIT_EFFECTS: Array[String] = [
	Lineages.START_ENERGY, Lineages.START_SHIELD, Lineages.LIFESTEAL, Lineages.HEAL_BONUS,
	Lineages.FIRST_ULTIMATE_DISCOUNT, Lineages.CANCEL_FIRST_HIT, Lineages.DODGE_FIRST_CONTROL,
]
const FLAGS: Array[String] = [Lineages.CANCEL_FIRST_HIT, Lineages.DODGE_FIRST_CONTROL]
const CAP_ID := "talent_bonus_cap"

var _talents := {}  # id -> row
var _tiers := {}  # tier -> row


## Takes the DataLoader tables "talents", "talent_tiers" and "balance". Missing values and invalid
## rows go to `loader.errors`.
func _init(loader: DataLoader, talents: Dictionary, tiers: Dictionary, balance: Dictionary) -> void:
	for row: Dictionary in tiers.values():
		_tiers[row["tier"]] = row
	for tier in range(1, PlayerState.TALENT_TIERS + 1):
		if not _tiers.has(tier):
			loader.errors.append("talent_tiers: missing tier %d" % tier)
	if not balance.has(CAP_ID) or not balance.has(MonsterCatalog.ENERGY_MAX_ID):
		loader.errors.append("balance: missing value \"%s\" or \"%s\""
				% [CAP_ID, MonsterCatalog.ENERGY_MAX_ID])
		return
	var cap: float = balance[CAP_ID]["value"]
	var energy_max: float = balance[MonsterCatalog.ENERGY_MAX_ID]["value"]
	for id: String in talents:
		var row: Dictionary = talents[id]
		var problem := _problem(row, cap, energy_max)
		if problem == "":
			_talents[id] = row
		else:
			loader.errors.append("talents: %s: %s" % [id, problem])


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Talents:
	return Talents.new(loader, loader.load_table("talents", data_dir),
			loader.load_table("talent_tiers", data_dir), loader.load_table("balance", data_dir))


## The talent ids a monster of `role` can choose from at `tier` (1 to 3), in file order.
func options(role: String, tier: int) -> PackedStringArray:
	var result := PackedStringArray()
	for id: String in _talents:
		if _talents[id]["role"] == role and _talents[id]["tier"] == tier:
			result.append(id)
	return result


## Copy of a talent row ({id, role, tier, effect, value}), {} if unknown.
func talent(id: String) -> Dictionary:
	return _talents.get(id, {}).duplicate()


## {min_level, essences} of `tier`.
func tier_cost(tier: int) -> Dictionary:
	var row: Dictionary = _tiers[tier]
	return {"min_level": row["min_level"], "essences": row["essences"]}


## A copy of `definition` with the stat talents of `chosen` (C3 `talents`: one id or null per tier).
## Two talents on the same stat add up.
func boosted(definition: MonsterDef, chosen: Array) -> MonsterDef:
	var shares := {}
	for row in _active(definition.role, chosen):
		if row["effect"] in Upgrades.RELIC_STATS:
			shares[row["effect"]] = shares.get(row["effect"], 0.0) + row["value"]
	var stats := {}
	for stat in Upgrades.RELIC_STATS:
		stats[stat] = roundi(definition.get(stat) * (1.0 + shares.get(stat, 0.0)))
	return definition.with_stats(stats)


## The unit bonuses of `chosen`: effect -> value (Lineages names). Values add up, flags stay 1.
func combat_effects(role: String, chosen: Array) -> Dictionary:
	var effects := {}
	for row in _active(role, chosen):
		var effect: String = row["effect"]
		if effect in FLAGS:
			effects[effect] = row["value"]
		elif effect in UNIT_EFFECTS:
			effects[effect] = effects.get(effect, 0.0) + row["value"]
	return effects


## The rows of the chosen ids that belong to `role` at their tier; stale ids are ignored.
func _active(role: String, chosen: Array) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i in chosen.size():
		if chosen[i] == null:
			continue
		var row: Dictionary = _talents.get(chosen[i], {})
		if not row.is_empty() and row["role"] == role and row["tier"] == i + 1:
			rows.append(row)
	return rows


static func _problem(row: Dictionary, cap: float, energy_max: float) -> String:
	if not row["role"] in MonsterDef.ROLES:
		return "unknown role \"%s\"" % row["role"]
	if row["tier"] < 1 or row["tier"] > PlayerState.TALENT_TIERS:
		return "tier must be 1 to %d" % PlayerState.TALENT_TIERS
	var effect: String = row["effect"]
	if not effect in Upgrades.RELIC_STATS and not effect in UNIT_EFFECTS:
		return "unknown effect \"%s\"" % effect
	var value: float = row["value"]
	if effect in FLAGS:
		return "" if value == 1.0 else "a flag has the value 1"
	var limit := cap * energy_max if effect == Lineages.START_ENERGY else cap
	if value <= 0.0 or value > limit + 0.0001:
		return "value must be > 0 and at most %s" % limit
	return ""
