extends SceneTree
## Headless search of the Well floor levels (E13-11):
##   godot --headless -s res://tools/balance/run_well.gd -- [--w20=6] [--w50=30] [--keep=5] [--write]
## Floors 1 to `keep` keep their level; from there the level rises in a straight line to floor 20,
## then to floor 50. Binary search of those two levels so the 45 min profile clears each on its
## target day. `--write` puts the levels into `well_floors.csv`.

const PROFILE := {"id": "45 min", "minutes_per_day": 45, "collections_per_day": 3}
const CASUAL := {"id": "20 min", "minutes_per_day": 20, "collections_per_day": 2}
const FLOORS_PATH := "res://data/well_floors.csv"

var _loader := DataLoader.new()
var _tables := {}
var _base: Array = []
var _keep := 5


func _init() -> void:
	quit(_main(OS.get_cmdline_user_args()))


func _main(args: PackedStringArray) -> int:
	var options := {"--w20": "6", "--w50": "30", "--keep": "5"}
	var write := false
	for arg in args:
		var parts := arg.split("=", true, 1)
		if arg == "--write":
			write = true
		elif parts.size() == 2 and options.has(parts[0]):
			options[parts[0]] = parts[1]
		else:
			printerr("invalid argument %s" % arg)
			return 1
	_keep = int(options["--keep"])
	for table: String in CombatEngine.TABLES + Campaign.OWN_TABLES + BalanceAudit.OWN_TABLES \
			+ BalanceAudit.AUDIT_TABLES:
		if not _tables.has(table):
			_tables[table] = _loader.load_table(table)
	if not _loader.errors.is_empty():
		for error in _loader.errors:
			printerr(error)
		return 1
	_base = _tables["well_floors"].values().map(func(row: Dictionary) -> int: return row["enemy_level"])
	var mid := _search(20, int(options["--w20"]), _base[_keep - 1], 0)
	var top := _search(50, int(options["--w50"]), mid, mid)
	var levels := _curve(mid, top)
	for profile: Dictionary in [PROFILE, CASUAL]:
		var report := _audit(profile, levels, 90)
		print("%s: Well 20 day %d, Well 50 day %d" % [profile["id"],
				report["milestones"].get("Well 20", 0), report["milestones"].get("Well 50", 0)])
	print("floor 20: %d, floor 50: %d" % [mid, top])
	print("levels: %s" % " ".join(levels.map(func(level: int) -> String: return str(level))))
	if write:
		_write(levels)
	return 0


## The level of `floor_number` (20 or 50) whose clear day is closest to `target`; `mid` is the level
## of floor 20 once known.
func _search(floor_number: int, target: int, lowest: int, mid: int) -> int:
	var low := lowest
	var high: int = PlayerState.LEVEL_MAX
	var days := {}
	while low < high:
		var level := (low + high) / 2
		days[level] = _clear_day(floor_number, level, mid, target)
		print("floor %d at level %d: day %d" % [floor_number, level, days[level]])
		if days[level] < target:
			low = level + 1
		else:
			high = level
	var below := maxi(low - 1, lowest)
	for level: int in [below, low]:
		if not days.has(level):
			days[level] = _clear_day(floor_number, level, mid, target)
	return below if target - days[below] < days[low] - target else low


## The first day the profile clears `floor_number`, past the target when it does not in time.
func _clear_day(floor_number: int, level: int, mid: int, target: int) -> int:
	var levels := _curve(level, level) if floor_number == 20 else _curve(mid, level)
	var limit := target * 2
	var day: int = _audit(PROFILE, levels, limit)["milestones"].get("Well %d" % floor_number, 0)
	return day if day > 0 else limit + 1


func _curve(mid: int, top: int) -> Array:
	return range(1, _base.size() + 1).map(func(number: int) -> int:
		if number <= _keep:
			return _base[number - 1]
		if number <= 20:
			return roundi(lerpf(_base[_keep - 1], mid, (number - _keep) / float(20 - _keep)))
		return roundi(lerpf(mid, top, (number - 20) / 30.0)))


func _audit(profile: Dictionary, levels: Array, days: int) -> Dictionary:
	var rows: Array = _tables["well_floors"].values()
	for i in rows.size():
		rows[i]["enemy_level"] = levels[i]
	return BalanceAudit.new(_loader, _tables).audit(profile, days)


## Only the `enemy_level` column changes.
func _write(levels: Array) -> void:
	var lines := FileAccess.get_file_as_string(FLOORS_PATH).split("\n")
	for i in levels.size():
		var cells := lines[i + 1].split(",")
		cells[2] = str(levels[i])
		lines[i + 1] = ",".join(cells)
	FileAccess.open(FLOORS_PATH, FileAccess.WRITE).store_string("\n".join(lines))
