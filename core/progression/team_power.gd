class_name TeamPower
extends RefCounted
## Power of a team (contract C4 `team_power`): the sum over its monsters of the power budget
## without the kit (GDD §7), at their level, stars and relics. Talents are alternatives and do not
## count.

var _catalog: MonsterCatalog
var _upgrades: Upgrades
var _growth := 0.0
## Share of power one per mille (or energy point) of a Storyteller bonus is worth beyond the stats.
var _skill_weight := 0.0
var _unique_weight := 0.0
var _energy_weight := 0.0


## `tables` holds "monsters", "skills", "balance", "awakening" and "relic_stats".
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var balance: Dictionary = tables.get("balance", {})
	_catalog = MonsterCatalog.new(loader, tables.get("monsters", {}), tables.get("skills", {}),
			balance)
	_upgrades = Upgrades.new(loader, tables.get("awakening", {}), tables.get("relic_stats", {}),
			balance)
	_growth = balance.get("stat_growth_per_level", {}).get("value", 0.0)
	_skill_weight = balance.get("gear_power_skill_power", {}).get("value", 0.0)
	_unique_weight = balance.get("gear_power_unique", {}).get("value", 0.0)
	_energy_weight = balance.get("gear_power_start_energy", {}).get("value", 0.0)


## Power of C1 units as they fight (their own level, stars and relics), with their side's bonus.
func of_units(units: Array, bonus := {}) -> int:
	var total := 0.0
	for unit: Dictionary in units:
		total += _budget(unit["monster_id"], unit, bonus.get("main", {}))
	return roundi(total * _extra_factor(bonus))


## Power of the units of `team` that `state` owns, with `bonus` (C1 v6, the Storyteller gear);
## null is the gear `state` wears, {} none.
func of(state: PlayerState, team: Array, bonus: Variant = null) -> int:
	if bonus == null:
		bonus = state.get_storyteller_bonus()
	var total := 0.0
	for unit: Dictionary in team:
		var id: String = unit.get("monster_id", "")
		if state.owns(id):
			total += _budget(id, state.get_monster(id), bonus.get("main", {}))
	return roundi(total * _extra_factor(bonus))


## `main`: per mille by stat, applied like the engine does at spawn (C1 v6).
func _budget(id: String, owned: Dictionary, main := {}) -> float:
	if not _catalog.has(id):
		return 0.0
	var definition := _upgrades.combat_definition(_catalog.get_def(id), owned, _growth)
	if not main.is_empty():
		var stats := {}
		for stat: String in ["hp", "atk", "def", "spd"]:
			stats[stat] = (definition.get(stat) * (1000 + main.get(stat, 0)) + 500) / 1000
		definition = definition.with_stats(stats)
	return definition.budget_without_kit(_catalog.budget_weights)


## What skill power and the unique effects add, which no stat shows.
func _extra_factor(bonus: Dictionary) -> float:
	var extra: float = bonus.get("main", {}).get("skill_power", 0) * _skill_weight
	for unique: Dictionary in bonus.get("unique", []):
		var weight := _energy_weight if unique["effect"] == "start_energy" else _unique_weight
		extra += unique["value"] * weight
	return 1.0 + extra / 1000.0
