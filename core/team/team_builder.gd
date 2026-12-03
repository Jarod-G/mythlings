class_name TeamBuilder
extends RefCounted
## The team screen's auto-fill (E10-49): the most powerful monsters, with at least one guardian and
## one support when owned, the fighters in front and the ranged and support behind. Only power and
## roles count: no element, synergy or enemy. Deterministic: ties break on the monster id.

const TANK := "guardian"
const HEALER := "support"
## The roles that stand in the front row; the others stand behind.
const FRONT_ROLES: Array[String] = ["guardian", "blade", "stalker"]


## `owned` is [{monster_id, power, role}]; returns the units of a team (contract C3):
## [{monster_id, row, col}], at most `PlayerState.TEAM_SIZE_MAX` of them.
static func auto_fill(owned: Array) -> Array[Dictionary]:
	var ranked := owned.duplicate()
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["power"] > b["power"] or (a["power"] == b["power"] and a["monster_id"] < b["monster_id"]))
	var size := mini(PlayerState.TEAM_SIZE_MAX, ranked.size())
	var chosen := ranked.slice(0, size)
	var reserved: Array[String] = []
	for role in [TANK, HEALER]:
		var held := chosen.filter(func(c: Dictionary) -> bool: return c["role"] == role)
		if not held.is_empty():
			reserved.append(held[0]["monster_id"])
			continue
		var candidates := ranked.slice(size).filter(
				func(c: Dictionary) -> bool: return c["role"] == role)
		if candidates.is_empty() or chosen.is_empty():
			continue
		# The weakest monster that is not the one kept for the other role gives its place.
		for i in range(chosen.size() - 1, -1, -1):
			if not chosen[i]["monster_id"] in reserved:
				chosen[i] = candidates[0]
				reserved.append(candidates[0]["monster_id"])
				break
	return _place(chosen)


## Front roles on the front row, the rest behind, strongest first, left to right; a row that is
## full sends the next monster to the other one.
static func _place(chosen: Array) -> Array[Dictionary]:
	chosen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["power"] > b["power"] or (a["power"] == b["power"] and a["monster_id"] < b["monster_id"]))
	var counts := [0, 0]
	var team: Array[Dictionary] = []
	for monster: Dictionary in chosen:
		var row := 0 if monster["role"] in FRONT_ROLES else 1
		if counts[row] >= PlayerState.GRID_COLS:
			row = 1 - row
		team.append({"monster_id": monster["monster_id"], "row": row, "col": counts[row]})
		counts[row] += 1
	return team
