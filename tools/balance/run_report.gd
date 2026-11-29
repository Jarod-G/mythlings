extends SceneTree
## Headless command of the balance report (E9-2):
##   godot --headless -s res://tools/balance/run_report.gd -- --out=<report.csv> [--seed=1]
##       [--matchups=N] [--boss-runs=N] [--level=N]
## Relative paths start at the project folder. Exit code 0 on success, 1 on any error.

const USAGE := "usage: godot --headless -s res://tools/balance/run_report.gd -- --out=<report.csv> " \
		+ "[--seed=1] [--matchups=N] [--boss-runs=N] [--level=N]"
const DEFAULT_SEED := 1
## Command option -> BalanceReport setting it overrides.
const SETTINGS := {"--matchups": "matchups", "--boss-runs": "boss_runs", "--level": "level"}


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
	var tables := {}
	for table: String in CombatEngine.TABLES:
		tables[table] = loader.load_table(table)
	var report := BalanceReport.new(loader, tables)
	if not loader.errors.is_empty():
		return _fail(loader.errors)
	for option: String in SETTINGS:
		if options.has(option):
			report.set(SETTINGS[option], int(options[option]))
	var rows := report.run(int(options.get("--seed", DEFAULT_SEED)))
	if rows.is_empty():
		return _fail(report.errors)
	var path: String = options["--out"]
	if path.is_relative_path():
		path = ProjectSettings.globalize_path("res://").path_join(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return _fail(PackedStringArray(["cannot write %s" % path]))
	file.store_string(report.to_csv(rows))
	file.close()
	print("%d monsters written to %s" % [rows.size(), path])
	print("Outside [%d %%, %d %%]:" % [roundi(report.win_rate_min * 100), roundi(report.win_rate_max * 100)])
	for row: Dictionary in rows:
		if row["outlier"]:
			print("  %s: %.1f %% (impact %+.1f)" % [row["monster_id"], row["win_rate"] * 100, row["impact"] * 100])
	return 0


func _fail(problems: PackedStringArray) -> int:
	for problem in problems:
		printerr(problem)
	return 1
