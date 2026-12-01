class_name EventBoard
extends RefCounted
## What the Événements tab lists (E11-10), from `events.csv`, one row per event in screen order:
## `screen` is the screen it opens ("" while it is not built), `mode` the `mode_unlocks.csv` row
## that opens it ("" for none), `reset` when it renews: "daily", "weekly" or "" (never).

const RESETS := ["", "daily", "weekly"]

var _rows: Array[Dictionary] = []
var _unlocks: UnlockRules


## `table` is the DataLoader "events" table. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary, unlocks: UnlockRules) -> void:
	_unlocks = unlocks
	for id: String in table:
		var row: Dictionary = table[id]
		if not row["reset"] in RESETS:
			loader.errors.append("events: %s: unknown reset \"%s\"" % [id, row["reset"]])
		elif row["mode"] != "" and not row["mode"] in unlocks.modes():
			loader.errors.append("events: %s: unknown mode \"%s\"" % [id, row["mode"]])
		else:
			_rows.append(row)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> EventBoard:
	return EventBoard.new(loader, loader.load_table("events", data_dir),
			UnlockRules.load_from(loader, data_dir))


## Every event at the Unix time `now`: {id, screen, mode, locked, open (built and unlocked),
## reset_in (seconds to its renewal; 0 if it never renews or is not open)}.
func entries(rank: int, chapters_done: int, now: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row in _rows:
		var mode: String = row["mode"]
		var locked := mode != "" and not _unlocks.is_unlocked(mode, rank, chapters_done)
		var open: bool = row["screen"] != "" and not locked
		var reset: String = row["reset"]
		var reset_in := 0
		if open and reset != "":
			reset_in = GameDay.next_reset(now, reset == "weekly") - now
		result.append({"id": row["id"], "screen": row["screen"], "mode": mode,
				"locked": locked, "open": open, "reset_in": reset_in})
	return result
