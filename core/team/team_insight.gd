class_name TeamInsight
extends RefCounted
## What the Team tab explains (E10-4b): a monster's current stats, whether it can be upgraded now,
## and what a team brings together: elements covered, lineage bonuses and hidden links.

var _catalog: MonsterCatalog
var _upgrades: Upgrades
var _talents: Talents
var _leveling: Leveling
var _lineages: Lineages
var _links: HiddenLinks
var _power: TeamPower
var _growth := 0.0
var _duos := {}  # duo_effects rows


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> TeamInsight:
	var insight := TeamInsight.new()
	insight._catalog = MonsterCatalog.load_from(loader, data_dir)
	insight._upgrades = Upgrades.load_from(loader, data_dir)
	insight._talents = Talents.load_from(loader, data_dir)
	insight._leveling = Leveling.load_from(loader, data_dir)
	insight._lineages = Lineages.new(loader, loader.load_table("lineages", data_dir))
	insight._links = HiddenLinks.load_from(loader, data_dir)
	insight._growth = loader.load_table("balance", data_dir)["stat_growth_per_level"]["value"]
	insight._duos = loader.load_table("duo_effects", data_dir)
	var tables := {}
	for table: String in ["monsters", "skills", "balance", "awakening", "relic_stats"]:
		tables[table] = loader.load_table(table, data_dir)
	insight._power = TeamPower.new(loader, tables)
	return insight


func team_power() -> TeamPower:
	return _power


## An owned monster as it fights: level, awakening and relics, then stat talents.
func stats(state: PlayerState, monster_id: String) -> MonsterDef:
	var owned := state.get_monster(monster_id)
	return _talents.boosted(_upgrades.combat_definition(_catalog.get_def(monster_id), owned,
			_growth), owned["talents"])


## The best of each stat any monster of the game has at `level`: {hp, atk, def, spd}.
func best_stats(level: int) -> Dictionary:
	var best := {"hp": 0.0, "atk": 0.0, "def": 0.0, "spd": 0.0}
	for id in _catalog.ids():
		var at := _catalog.get_def(id).at_level(level, _growth)
		for stat: String in best:
			best[stat] = maxf(best[stat], at.get(stat))
	return best


## The power of an owned monster alone (C4 `team_power`).
func power(state: PlayerState, monster_id: String) -> int:
	return _power.of(state, [{"monster_id": monster_id}])


## What the next level adds to the stats an owned monster fights with: {hp, atk, def}.
func level_gain(state: PlayerState, monster_id: String) -> Dictionary:
	var now := stats(state, monster_id)
	var owned := state.get_monster(monster_id)
	owned["level"] += 1
	var next := _talents.boosted(_upgrades.combat_definition(_catalog.get_def(monster_id), owned,
			_growth), owned["talents"])
	return {"hp": next.hp - now.hp, "atk": next.atk - now.atk, "def": next.def - now.def}



## The level cap of `state` before its Rank's (`Leveling.cap_for`).
func level_cap(state: PlayerState, server_cap := 0) -> int:
	return _leveling.cap_for(state, server_cap)


## Which of "level", "awaken" and "talent" can be paid now (E10-62), under the level cap the server
## gave (`server_cap`, 0 if unknown). Relics are left out: gold alone would mark almost everyone.
## Tried on one copy of the state: a refused change leaves it as it was; after an accepted one the copy
## is made again, so that what one action costs does not hide the others.
func available_actions(state: PlayerState, monster_id: String, server_cap := 0) -> PackedStringArray:
	var actions := PackedStringArray()
	if not state.owns(monster_id):
		return actions
	var definition := _catalog.get_def(monster_id)
	var copy := PlayerState.from_dict(state.to_dict())
	var now := copy.get_updated_at()
	if copy.level_up(monster_id, _leveling, server_cap, now).is_empty():
		actions.append("level")
		copy = PlayerState.from_dict(state.to_dict())
	if copy.awaken(definition, _upgrades, now).is_empty():
		actions.append("awaken")
		copy = PlayerState.from_dict(state.to_dict())
	var tier: int = state.get_monster(monster_id)["talents"].find(null) + 1
	if tier > 0:
		var options := _talents.options(definition.role, tier)
		if not options.is_empty() \
				and copy.choose_talent(definition, tier, options[0], _talents, now).is_empty():
			actions.append("talent")
	return actions


## The places in `ids` of the monsters a level can be paid for now, the lowest level first (tie:
## the order of `ids`): the arrows of Home (#907).
func ready_to_level(state: PlayerState, ids: Array, server_cap := 0) -> Array[int]:
	var places: Array[int] = []
	for i in ids.size():
		if "level" in available_actions(state, ids[i], server_cap):
			places.append(i)
	places.sort_custom(func(a: int, b: int) -> bool:
		var first: int = state.get_monster(ids[a])["level"]
		var second: int = state.get_monster(ids[b])["level"]
		return a < b if first == second else first < second)
	return places


## How many levels `monster_id` could gain alone now: Souls, gold and cap of today (#917). No copy of
## the state: cheap enough for the whole Grimoire.
func levels_ready(state: PlayerState, monster_id: String, server_cap := 0) -> int:
	if not state.owns(monster_id):
		return 0
	var weekly_cap := _leveling.cap_for(state, server_cap)
	var cap := _leveling.max_level(weekly_cap, state.get_storyteller_rank())
	var level: int = state.get_monster(monster_id)["level"]
	var souls := state.get_currency("souls")
	var gold := state.get_currency("gold")
	var count := 0
	while level + count < cap:
		souls -= _leveling.souls_to_next(level + count, weekly_cap)
		gold -= _leveling.gold_to_next(level + count, weekly_cap)
		if souls < 0 or gold < 0:
			break
		count += 1
	return count


## True when a level, a star or a new talent can be paid now: stops at the first one that can.
func is_upgradable(state: PlayerState, monster_id: String, server_cap := 0) -> bool:
	return levels_ready(state, monster_id, server_cap) > 0 or can_improve(state, monster_id)


## True when a star or a new talent can be paid now.
func can_improve(state: PlayerState, monster_id: String) -> bool:
	if not state.owns(monster_id):
		return false
	# Tried on a copy: a refused change leaves it as it was, the first accepted one answers.
	var copy := PlayerState.from_dict(state.to_dict())
	var now := copy.get_updated_at()
	var definition := _catalog.get_def(monster_id)
	if copy.awaken(definition, _upgrades, now).is_empty():
		return true
	var tier: int = copy.get_monster(monster_id)["talents"].find(null) + 1
	if tier == 0:
		return false
	var options := _talents.options(definition.role, tier)
	return not options.is_empty() \
			and copy.choose_talent(definition, tier, options[0], _talents, now).is_empty()


## The hidden links of `team` (C3 units): {active: [{id, shield, units}], separated: [{id, units}]},
## `units` being indexes in `team`.
func links(team: Array) -> Dictionary:
	return {"active": _links.active(team), "separated": _links.separated(team)}


## What link `id` does: {shield (share of max HP), type, shape} of its duo, "" without one.
func link_effect(id: String) -> Dictionary:
	var result := {"shield": _links.shield(id), "type": "", "shape": ""}
	for row: Dictionary in _duos.values():
		if row["skill_id"] == id:
			result["type"] = row["type"]
			result["shape"] = row["shape"]
			break
	return result


## What `team` (C3 units) brings: {elements (ids, in the order of C2), strong_against (the
## elements they beat), lineages: [{lineage, count}] for those whose bonus is active, links:
## [active hidden link ids]}.
func synergies(team: Array) -> Dictionary:
	var units := team.filter(
			func(unit: Dictionary) -> bool: return _catalog.has(unit["monster_id"]))
	var elements := {}
	var counts := {}
	for unit: Dictionary in units:
		var definition := _catalog.get_def(unit["monster_id"])
		elements[definition.element] = true
		counts[definition.lineage] = counts.get(definition.lineage, 0) + 1
	var covered := MonsterDef.ELEMENTS.filter(
			func(element: String) -> bool: return elements.has(element))
	var strong := MonsterDef.ELEMENTS.filter(func(element: String) -> bool:
		return covered.any(
				func(own: String) -> bool: return element in TypeChart.BEATS.get(own, [])))
	var lineages := []
	for lineage: String in MonsterDef.LINEAGES:
		var count: int = counts.get(lineage, 0)
		if count > 0 and not _lineages.bonuses(lineage, count).is_empty():
			lineages.append({"lineage": lineage, "count": count})
	return {"elements": covered, "strong_against": strong, "lineages": lineages,
			"links": _links.active(units).map(
					func(link: Dictionary) -> String: return link["id"])}
