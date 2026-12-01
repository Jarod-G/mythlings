extends SceneTree
## Headless command of the difficulty tuning (E13-4):
##   godot --headless -s res://tools/balance/run_levels.gd -- [--minutes=45] [--target=0.7] [--guardian=0.4] [--days=30]
## Prints `level id,enemy level` for every campaign level the profile reaches: the enemy level that
## gives the target win chance to the team the profile has at its first try. Data are not changed.


func _init() -> void:
	quit(_main(OS.get_cmdline_user_args()))


func _main(args: PackedStringArray) -> int:
	var options := {"--minutes": "45", "--target": "0.7", "--guardian": "0.4", "--days": "30"}
	for arg in args:
		var parts := arg.split("=", true, 1)
		if parts.size() != 2 or not options.has(parts[0]):
			printerr("invalid argument %s" % arg)
			return 1
		options[parts[0]] = parts[1]
	var loader := DataLoader.new()
	var audit := BalanceAudit.load_audit(loader)
	if not loader.errors.is_empty():
		for error in loader.errors:
			printerr(error)
		return 1
	var minutes := int(options["--minutes"])
	var profile := {"id": "%d min" % minutes, "minutes_per_day": minutes,
			"collections_per_day": 3 if minutes >= 45 else 2}
	var levels := audit.tune_levels(profile, int(options["--days"]),
			float(options["--target"]), float(options["--guardian"]))
	for level_id: String in levels:
		print("%s,%d" % [level_id, levels[level_id]])
	return 0
