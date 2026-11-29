class_name CombatOrders
extends RefCounted
## The pre-combat orders of a unit (contract C1 §2, GDD §5): which enemy it prefers to attack, and
## when it fires its ultimate. Pure rules over CombatUnits, no state.
##
## Orders are preferences: a unit only picks among the enemies it can reach (back-row protection;
## Stalkers reach everyone), and falls back to `closest` when none matches.

const CLOSEST := "closest"
const WEAKEST := "weakest"
const BACK_ROW := "back_row"
const SUPPORT := "support"

const ASAP := "asap"
const BOSS_BELOW := "boss_below_50"
const ALLY_BELOW := "ally_below_30"

const STALKER_ROLE := "stalker"
const SUPPORT_ROLE := "support"


## The enemy `attacker` attacks, among the living `foes`. `closest` is the default rule of the
## attacker's role: melee, or the Stalker rule. Null when there is no foe.
static func pick_target(attacker: CombatUnit, foes: Array[CombatUnit]) -> CombatUnit:
	var stalker := attacker.definition.role == STALKER_ROLE
	var cells: Array[Vector2i] = []
	for foe in foes:
		cells.append(foe.cell)
	var reachable := Grid.reachable(cells, stalker)
	var preferred: Array[CombatUnit] = []
	for foe in foes:
		if foe.cell in reachable and _matches(attacker.target_order, foe):
			preferred.append(foe)
	if attacker.target_order != CLOSEST and not preferred.is_empty():
		if attacker.target_order == WEAKEST:
			preferred = _lowest_hp(preferred)
		var candidates: Array[Vector2i] = []
		for foe in preferred:
			candidates.append(foe.cell)
		return _at(preferred, Grid.closest(attacker.cell, candidates))
	if stalker:
		var hp := {}
		for foe in foes:
			hp[foe.cell] = foe.hp
		return _at(foes, Grid.stalker_target(hp))
	return _at(foes, Grid.melee_target(attacker.cell, cells, false))


## True when the ultimate order of `caster` lets it cast now. `allies` and `foes` hold every unit
## of each side, KO included. Thresholds are shares of max HP. `boss_below_50` casts as soon as
## possible when the other side has no boss; a KO boss counts as below the threshold.
static func allows_ultimate(caster: CombatUnit, allies: Array[CombatUnit], foes: Array[CombatUnit],
		boss_threshold: float, ally_threshold: float) -> bool:
	match caster.ultimate_order:
		BOSS_BELOW:
			var has_boss := false
			for foe in foes:
				if not foe.definition.is_boss:
					continue
				has_boss = true
				if foe.hp < foe.max_hp * boss_threshold:
					return true
			return not has_boss
		ALLY_BELOW:
			for ally in allies:
				if ally.is_alive() and ally.hp < ally.max_hp * ally_threshold:
					return true
			return false
	return true


static func _matches(order: String, foe: CombatUnit) -> bool:
	match order:
		BACK_ROW:
			return foe.cell.y == Grid.BACK
		SUPPORT:
			return foe.definition.role == SUPPORT_ROLE
	return true


static func _lowest_hp(units: Array[CombatUnit]) -> Array[CombatUnit]:
	var lowest: Array[CombatUnit] = []
	for unit in units:
		if lowest.is_empty() or unit.hp < lowest[0].hp:
			lowest = [unit]
		elif unit.hp == lowest[0].hp:
			lowest.append(unit)
	return lowest


static func _at(units: Array[CombatUnit], cell: Vector2i) -> CombatUnit:
	for unit in units:
		if unit.cell == cell:
			return unit
	return null
