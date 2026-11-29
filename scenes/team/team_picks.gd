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


static func has(team: Array, monster_id: String) -> bool:
	return team.any(func(unit: Dictionary) -> bool: return unit["monster_id"] == monster_id)
