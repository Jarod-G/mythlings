extends SceneTree
## CI check of the pacing targets (E13-6, `docs/DECISIONS.md` "Pacing targets"):
##   godot --headless -s res://tools/balance/check_pacing.gd -- [--out=build/balance/pacing.csv]
## Runs the economy simulator, prints and writes one CSV row per play profile, and exits 1 when a
## profile reaches its power target outside its day range (or never), or on a data error.

const COLUMNS: Array[String] = ["id", "minutes_per_day", "days", "target_min_days",
		"target_max_days", "verdict", "power", "level", "stars", "relic_plus",
		"rare_day", "epic_day", "legendary_day", "mythic_day", "maxed_day"]


func _init() -> void:
	quit(_main(OS.get_cmdline_user_args()))


func _main(args: PackedStringArray) -> int:
	var out := "build/balance/pacing.csv"
	for arg in args:
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var loader := DataLoader.new()
	var simulator := EconomySimulator.load_from(loader)
	if not loader.errors.is_empty():
		printerr("data errors:\n%s" % "\n".join(loader.errors))
		return 1
	var rows := simulator.run()
	# The same days without the Storyteller gear: monster progression alone stays on target too.
	simulator.with_gear = false
	var bare := simulator.run()
	var lines := PackedStringArray([",".join(COLUMNS)])
	for row: Dictionary in rows:
		lines.append(",".join(COLUMNS.map(func(column: String) -> String:
			var value: Variant = row[column]
			return "%.3f" % value if value is float else str(value))))
	var path := ProjectSettings.globalize_path("res://").path_join(out)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("cannot write %s" % out)
		return 1
	file.store_string("\n".join(lines) + "\n")
	print("\n".join(lines))
	var off := EconomySimulator.off_target(rows)
	for line in EconomySimulator.off_target(bare):
		off.append("without gear, " + line)
	for row: Dictionary in bare:
		print("without gear: %s, %d days, %s" % [row["id"], row["days"], row["verdict"]])
	for line in off:
		printerr("OFF TARGET: %s" % line)
	return 1 if not off.is_empty() else 0
