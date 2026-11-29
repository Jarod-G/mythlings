extends SceneTree
## Headless command of the team search (E9-4):
##   godot --headless -s res://tools/balance/run_search.gd -- --out=<report.csv> [--seed=1]
##       [--population=N] [--generations=N] [--level=N]
## Writes one line per Titan and affix, and prints the monsters most used by the best teams.
## Relative paths start at the project folder. Exit code 0 on success, 1 on any error.

const USAGE := "usage: godot --headless -s res://tools/balance/run_search.gd -- --out=<report.csv> " \
		+ "[--seed=1] [--population=N] [--generations=N] [--level=N]"
const SETTINGS := {"--population": "population", "--generations": "generations", "--level": "level"}


func _init() -> void:
	quit(_main(OS.get_cmdline_user_args()))


func _main(args: PackedStringArray) -> int:
	var options := {}
	for arg in args:
		var parts := arg.split("=", true, 1)
		if parts.size() != 2 or not (parts[0] in ["--out", "--seed"] or SETTINGS.has(parts[0])) \
				or (parts[0] != "--out" and not parts[1].is_valid_int()):
			return _fail(PackedStringArray(["invalid argument %s" % arg, USAGE]))
		options[parts[0]] = parts[1]
	if not options.has("--out"):
		return _fail(PackedStringArray([USAGE]))
	var loader := DataLoader.new()
	var search := TeamSearch.load_from(loader)
	if not loader.errors.is_empty():
		return _fail(loader.errors)
	for option: String in SETTINGS:
		if options.has(option):
			search.set(SETTINGS[option], int(options[option]))
	var rows := []
	for combo: Dictionary in search.combos():
		var row := search.best(combo["titan"], combo["affix"], int(options.get("--seed", 1)))
		if row.is_empty():
			return _fail(search.errors)
		print("%s %s: %d" % [row["titan"], row["affix"], row["score"]])
		rows.append(row)
	var path: String = options["--out"]
	if path.is_relative_path():
		path = "res://" + path
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return _fail(PackedStringArray(["cannot write %s" % path]))
	file.store_string(TeamSearch.to_csv(rows))
	var usage := TeamSearch.usage(rows)
	var ids := usage.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return usage[a] > usage[b])
	print("share of the best teams:")
	for id: String in ids:
		print("  %s %.0f %%" % [id, usage[id] * 100.0])
	return 0


func _fail(messages: PackedStringArray) -> int:
	for message in messages:
		printerr(message)
	return 1
