class_name UnlockRules
extends RefCounted
## What opens each game mode (E4-9, GDD §2), from `mode_unlocks.csv`: a minimum Storyteller Rank and
## a number of finished campaign chapters, both required. 0 means no condition.

var _rows := {}  # mode id -> row


## `table` is the DataLoader "mode_unlocks" table. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary) -> void:
	for mode: String in table:
		var row: Dictionary = table[mode]
		if row["rank"] < 0 or row["chapter"] < 0:
			loader.errors.append("mode_unlocks: %s: rank and chapter must be >= 0" % mode)
			continue
		_rows[mode] = row


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> UnlockRules:
	return UnlockRules.new(loader, loader.load_table("mode_unlocks", data_dir))


## Every mode id, in file order.
func modes() -> PackedStringArray:
	return PackedStringArray(_rows.keys())


## Storyteller Rank that opens `mode`; 0 when no rank is needed.
func required_rank(mode: String) -> int:
	return _rows[mode]["rank"] if _rows.has(mode) else 0


## Campaign chapter to finish to open `mode`; 0 when no chapter is needed.
func required_chapter(mode: String) -> int:
	return _rows[mode]["chapter"] if _rows.has(mode) else 0


## False for a mode the data does not list.
func is_unlocked(mode: String, rank: int, chapters_done: int) -> bool:
	return _rows.has(mode) and rank >= required_rank(mode) and chapters_done >= required_chapter(mode)
