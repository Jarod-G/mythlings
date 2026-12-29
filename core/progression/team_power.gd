class_name TeamPower
extends RefCounted
## Power of a team (contract C4 `team_power`): the sum over its monsters of the power budget
## without the kit (GDD §7), at their level, stars and relics. Talents are alternatives and do not
## count.

var _catalog: MonsterCatalog
var _upgrades: Upgrades
var _growth := 0.0
## Share of power one per mille (or energy point) of a Storyteller bonus is worth, as measured in
## real fights (`tools/balance/gear_values.gd`): the main stats by stat, the own effects, those with
## their own `gear_power_<effect>` apart.
var _main_weights := {}
var _unique_weight := 0.0
var _effect_weights := {}


## `tables` holds "monsters", "skills", "balance", "awakening" and "relic_stats".
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var balance: Dictionary = tables.get("balance", {})
	_catalog = MonsterCatalog.new(loader, tables.get("monsters", {}), tables.get("skills", {}),
			balance)
	_upgrades = Upgrades.new(loader, tables.get("awakening", {}), tables.get("relic_stats", {}),
			balance)
	_growth = balance.get("stat_growth_per_level", {}).get("value", 0.0)
	_unique_weight = balance.get("gear_power_unique", {}).get("value", 0.0)
	for stat: String in CombatLogValidator.STORYTELLER_STATS:
		_main_weights[stat] = balance.get("gear_power_" + stat, {}).get("value", 0.0)
	for effect: String in CombatLogValidator.STORYTELLER_EFFECTS:
		if balance.has("gear_power_" + effect):
			_effect_weights[effect] = balance["gear_power_" + effect]["value"]


## Power of C1 units as they fight (their own level, stars and relics), with their side's bonus.
func of_units(units: Array, bonus := {}) -> int:
	var total := 0.0
	for unit: Dictionary in units:
		total += _budget(unit["monster_id"], unit)
	return roundi(total * _gear_factor(bonus))


## Power of the units of `team` that `state` owns, with `bonus` (C1 v6, the Storyteller gear);
## null is the gear `state` wears, {} none.
func of(state: PlayerState, team: Array, bonus: Variant = null) -> int:
	if bonus == null:
		bonus = state.get_storyteller_bonus()
	var total := 0.0
	for unit: Dictionary in team:
		var id: String = unit.get("monster_id", "")
		if state.owns(id):
			total += _budget(id, state.get_monster(id))
	return roundi(total * _gear_factor(bonus))


func _budget(id: String, owned: Dictionary) -> float:
	if not _catalog.has(id):
		return 0.0
	var definition := _upgrades.combat_definition(_catalog.get_def(id), owned, _growth)
	return definition.budget_without_kit(_catalog.budget_weights)


## The Storyteller bonus (C1 v6), as a factor of the team's power.
func _gear_factor(bonus: Dictionary) -> float:
	var extra := 0.0
	var main: Dictionary = bonus.get("main", {})
	for stat: String in main:
		extra += main[stat] * _main_weights.get(stat, 0.0)
	for unique: Dictionary in bonus.get("unique", []):
		extra += unique["value"] * _effect_weights.get(unique["effect"], _unique_weight)
	return 1.0 + extra / 1000.0
