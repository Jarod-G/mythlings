class_name EnemyTeam
extends RefCounted
## An enemy team written in one CSV cell: "monster:row:col" entries separated by ";", 1 to 5 of
## them, one per cell.


## The [{monster_id, row, col}] of `text`. Every problem is added to `problems`.
static func parse(text: String, catalog: MonsterCatalog, problems: PackedStringArray) -> Array:
	var team := []
	var cells := {}
	for entry: String in text.split(";", false):
		var parts := entry.split(":")
		if parts.size() != 3 or not catalog.has(parts[0]) \
				or not parts[1] in ["0", "1"] or not parts[2] in ["0", "1", "2"] \
				or cells.has(parts[1] + parts[2]):
			problems.append("bad enemy \"%s\"" % entry)
			continue
		cells[parts[1] + parts[2]] = true
		team.append({"monster_id": parts[0], "row": parts[1].to_int(), "col": parts[2].to_int()})
	if team.is_empty() or team.size() > PlayerState.TEAM_SIZE_MAX:
		problems.append("an enemy team has 1 to %d units" % PlayerState.TEAM_SIZE_MAX)
	return team
