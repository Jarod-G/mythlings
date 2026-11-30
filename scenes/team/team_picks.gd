class_name TeamPicks
extends RefCounted
## What adding or removing one monster does to the saved team (E7-5), as the array that
## `PlayerState.set_team` takes (contract C3 team units). The core checks and stores it.


## `team` without `monster_id` if it was in it; otherwise with it, on the first free cell (front
## row first, left to right). Units that stay keep their cell and orders. A full team is returned
## unchanged.
static func toggled(team: Array, monster_id: String) -> Array:
	var result := team.duplicate(true)
	for i in result.size():
		if result[i]["monster_id"] == monster_id:
			result.remove_at(i)
			return result
	if result.size() >= PlayerState.TEAM_SIZE_MAX:
		return result
	var taken := result.map(func(unit: Dictionary) -> Vector2i: return Vector2i(unit["row"], unit["col"]))
	for row in PlayerState.GRID_ROWS:
		for col in PlayerState.GRID_COLS:
			if not Vector2i(row, col) in taken:
				result.append({"monster_id": monster_id, "row": row, "col": col})
				return result
	return result


## `team` with the unit on the cell `from` moved to the cell `to`, swapping with the one there.
## Cells are Vector2i(row, col); an empty `from` changes nothing.
static func moved(team: Array, from: Vector2i, to: Vector2i) -> Array:
	var result := team.duplicate(true)
	var mover := unit_at(result, from)
	if mover.is_empty():
		return result
	var other := unit_at(result, to)
	mover["row"] = to.x
	mover["col"] = to.y
	if not other.is_empty():
		other["row"] = from.x
		other["col"] = from.y
	return result


## `team` with `monster_id` dropped on `cell`: one already in the team moves there, swapping; a
## newcomer takes the cell and whoever stood there leaves. A newcomer to a free cell of a full team
## changes nothing.
static func placed(team: Array, monster_id: String, cell: Vector2i) -> Array:
	var result := team.duplicate(true)
	for unit: Dictionary in result:
		if unit["monster_id"] == monster_id:
			return moved(result, Vector2i(unit["row"], unit["col"]), cell)
	var other := unit_at(result, cell)
	if not other.is_empty():
		result.erase(other)
	elif result.size() >= PlayerState.TEAM_SIZE_MAX:
		return result
	result.append({"monster_id": monster_id, "row": cell.x, "col": cell.y})
	return result


## The unit of `team` on `cell` (not a copy), {} on an empty cell.
static func unit_at(team: Array, cell: Vector2i) -> Dictionary:
	for unit: Dictionary in team:
		if unit["row"] == cell.x and unit["col"] == cell.y:
			return unit
	return {}


static func has(team: Array, monster_id: String) -> bool:
	return team.any(func(unit: Dictionary) -> bool: return unit["monster_id"] == monster_id)
