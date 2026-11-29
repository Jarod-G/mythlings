class_name CatchUp
extends RefCounted
## The Wind of the Ancients (E6-9, GDD §6): more XP and gold the further a Storyteller is behind
## the reference rank (the server's median of active players), from `catchup_wind.csv`. It never
## changes captures. The cheaper levels far below the cap are `Leveling`'s.

var _steps: Array = []  # rows, min_gap rising


## `table` is the DataLoader "catchup_wind" table. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary) -> void:
	var gap := 0
	for row: Dictionary in table.values():
		if row["min_gap"] <= gap or row["multiplier"] < 1.0:
			loader.errors.append("catchup_wind: invalid step \"%s\"" % row["id"])
			continue
		gap = row["min_gap"]
		_steps.append(row)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> CatchUp:
	return CatchUp.new(loader, loader.load_table("catchup_wind", data_dir))


## Factor on XP and gold for a Storyteller of `rank`; 1 while the reference rank is unknown (0).
func multiplier(rank: int, reference_rank: int) -> float:
	var result := 1.0
	for row: Dictionary in _steps:
		if reference_rank - rank >= row["min_gap"]:
			result = row["multiplier"]
	return result


## `amount` of XP or gold with the wind.
func boost(amount: int, rank: int, reference_rank: int) -> int:
	return roundi(amount * multiplier(rank, reference_rank))
