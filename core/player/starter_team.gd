class_name StarterTeam
extends RefCounted
## The monsters a new player starts with (E5-7, decision on #140), from `starter_team.csv`: one row
## per monster with its cell. The caller grants it when it opens the game.

var _team: Array = []  # C3 team units


## `table` is the DataLoader "starter_team" table. An invalid team stays empty; every problem goes
## to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary, catalog: MonsterCatalog) -> void:
	var team := []
	var cells := {}
	for id: String in table:
		var row: Dictionary = table[id]
		var cell := Vector2i(row["col"], row["row"])
		if not catalog.has(id) or cell.y < 0 or cell.y >= PlayerState.GRID_ROWS or cell.x < 0 \
				or cell.x >= PlayerState.GRID_COLS or cells.has(cell):
			loader.errors.append("starter_team: invalid monster or cell \"%s\"" % id)
			return
		cells[cell] = true
		team.append({"monster_id": id, "row": cell.y, "col": cell.x})
	if team.size() != PlayerState.TEAM_SIZE_MAX:
		loader.errors.append("starter_team: needs %d monsters" % PlayerState.TEAM_SIZE_MAX)
		return
	_team = team


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> StarterTeam:
	return StarterTeam.new(loader, loader.load_table("starter_team", data_dir),
			MonsterCatalog.load_from(loader, data_dir))


## Gives the starter team to a player who owns no monster. False, with no change, otherwise.
func grant(state: PlayerState, now: int) -> bool:
	return not _team.is_empty() and state.grant_starter_team(_team, now)
