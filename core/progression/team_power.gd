class_name TeamPower
extends RefCounted
## Power of a team (contract C4 `team_power`): the sum over its monsters of the power budget
## without the kit (GDD §7), at their level, stars and relics. Talents are alternatives and do not
## count.

var _catalog: MonsterCatalog
var _upgrades: Upgrades
var _growth := 0.0


## `tables` holds "monsters", "skills", "balance", "awakening" and "relic_stats".
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var balance: Dictionary = tables.get("balance", {})
	_catalog = MonsterCatalog.new(loader, tables.get("monsters", {}), tables.get("skills", {}),
			balance)
	_upgrades = Upgrades.new(loader, tables.get("awakening", {}), tables.get("relic_stats", {}),
			balance)
	_growth = balance.get("stat_growth_per_level", {}).get("value", 0.0)


## Power of the units of `team` that `state` owns.
func of(state: PlayerState, team: Array) -> int:
	var total := 0.0
	for unit: Dictionary in team:
		var id: String = unit.get("monster_id", "")
		if state.owns(id) and _catalog.has(id):
			total += _upgrades.combat_definition(_catalog.get_def(id), state.get_monster(id),
					_growth).budget_without_kit(_catalog.budget_weights)
	return roundi(total)
