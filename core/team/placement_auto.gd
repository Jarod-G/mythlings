class_name PlacementAuto
extends RefCounted
## The Auto button of the pre-fight composition (E10-64): it only arranges. Guardians and Blades go in
## front, Arcanists and Stalkers behind, the other roles where there is room; the empty cells of the
## team are filled with the strongest free monsters, preferring the lineage that is already most
## present when two are equally strong. It never touches orders: they are not part of its input or its
## answer. Deterministic: ties break on the monster id.

## The roles that stand in front, and the ones that stand behind.
const FRONT_ROLES: Array[String] = ["guardian", "blade"]
const BACK_ROLES: Array[String] = ["arcanist", "stalker"]


## `placed` and `free` are [{index, monster_id, power, role, lineage}] (`index` is the caller's own
## key). `placed` are the monsters on the grid now, `free` the ones that could join; `size` the team
## size. Returns [{index, row, col}] for the whole team: the placed ones and the free ones that fill it.
static func arrange(placed: Array, free: Array, size: int, rows: int, cols: int) -> Array[Dictionary]:
	var team := placed.duplicate()
	var lineages := {}
	for monster: Dictionary in team:
		lineages[monster["lineage"]] = lineages.get(monster["lineage"], 0) + 1
	var favoured := ""
	for lineage: String in lineages:
		if favoured == "" or lineages[lineage] > lineages[favoured] \
				or (lineages[lineage] == lineages[favoured] and lineage < favoured):
			favoured = lineage
	var candidates := free.duplicate()
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["power"] != b["power"]:
			return a["power"] > b["power"]
		var a_fits: bool = a["lineage"] == favoured
		var b_fits: bool = b["lineage"] == favoured
		if a_fits != b_fits:
			return a_fits
		return a["monster_id"] < b["monster_id"])
	while team.size() < size and not candidates.is_empty():
		team.append(candidates.pop_front())
	return _rows(team, rows, cols)


## The monsters of `team` on the grid: front roles ahead, back roles behind, the rest where there is
## room (behind first), strongest first, left to right.
static func _rows(team: Array, rows: int, cols: int) -> Array[Dictionary]:
	var strongest := func(a: Dictionary, b: Dictionary) -> bool:
		return a["power"] > b["power"] or (a["power"] == b["power"] and a["monster_id"] < b["monster_id"])
	var front: Array = team.filter(func(m: Dictionary) -> bool: return m["role"] in FRONT_ROLES)
	var back: Array = team.filter(func(m: Dictionary) -> bool: return m["role"] in BACK_ROLES)
	var others: Array = team.filter(func(m: Dictionary) -> bool:
		return not m["role"] in FRONT_ROLES and not m["role"] in BACK_ROLES)
	for group: Array in [front, back, others]:
		group.sort_custom(strongest)
	# A row holds `cols`: the overflow of one goes to the other.
	while front.size() > cols:
		back.append(front.pop_back())
	while back.size() > cols:
		front.append(back.pop_back())
	for monster: Dictionary in others:
		if back.size() < cols:
			back.append(monster)
		else:
			front.append(monster)
	front.sort_custom(strongest)
	back.sort_custom(strongest)
	var result: Array[Dictionary] = []
	for row in rows:
		var group: Array = front if row == 0 else back
		for col in mini(group.size(), cols):
			result.append({"index": group[col]["index"], "row": row, "col": col})
	return result
