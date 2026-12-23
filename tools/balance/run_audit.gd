extends SceneTree
## Headless command of the balance audit (E13-1):
##   godot --headless -s res://tools/balance/run_audit.gd -- [--days=60] [--out=audit.md]
## Prints the Markdown tables of `docs/BALANCE.md` (or writes them to a file, relative to the
## project folder). Exit code 0 on success, 1 on any error.

const PROFILES := [
	{"id": "5 min", "minutes_per_day": 5, "collections_per_day": 1},
	{"id": "20 min", "minutes_per_day": 20, "collections_per_day": 2},
	{"id": "45 min", "minutes_per_day": 45, "collections_per_day": 3},
]
const DAYS := 60
## A share of winning placements this high (or as low as its complement) makes the placement moot.
const MOOT_SHARE := 0.9


func _init() -> void:
	quit(_main(OS.get_cmdline_user_args()))


func _main(args: PackedStringArray) -> int:
	var options := {"--days": str(DAYS), "--out": ""}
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
	var days := int(options["--days"])
	audit.placement_test = true
	var reports := PROFILES.map(func(profile: Dictionary) -> Dictionary:
		return audit.audit(profile, days))
	var text := _markdown(reports, days) + _regions(reports, Campaign.load_from(loader))
	if options["--out"] == "":
		print(text)
		return 0
	var file := FileAccess.open(
			ProjectSettings.globalize_path("res://").path_join(options["--out"]), FileAccess.WRITE)
	if file == null:
		printerr("cannot write %s" % options["--out"])
		return 1
	file.store_string(text)
	return 0


func _markdown(reports: Array, days: int) -> String:
	var lines: PackedStringArray = []
	var names: Array = reports.map(func(report: Dictionary) -> String: return report["profile"])
	var milestones: Array = []
	var levels: Array = []
	var floors: Array = []
	for report: Dictionary in reports:
		for key: String in report["milestones"]:
			if not key in milestones:
				milestones.append(key)
		for key: String in report["levels"]:
			if not key in levels:
				levels.append(key)
		for key: int in report["well"]:
			if not key in floors:
				floors.append(key)
	milestones.sort_custom(func(a: String, b: String) -> bool:
		return a.naturalnocasecmp_to(b) < 0)
	floors.sort()

	_table(lines, "Milestones (first day, - = not in %d days)" % days, "Milestone", names)
	for key: String in milestones:
		_row(lines, key, reports, func(r: Dictionary) -> String:
			var day: int = r["milestones"].get(key, 0)
			return str(day) if day > 0 else "-")

	_table(lines, "State at day %d" % days, "Value", names)
	for key: String in ["rank", "level", "stars", "relic_plus", "power", "well_floor", "fights",
			"sweeps"]:
		_row(lines, key, reports, func(r: Dictionary) -> String: return _number(r[key]))
	_row(lines, "unused minutes per day", reports, func(r: Dictionary) -> String:
		return _number(r["idle_minutes"] / days))
	for kind: String in ["new", "duplicate"]:
		_row(lines, "%s captures per day" % kind, reports, func(r: Dictionary) -> String:
			return _number(float(r["captures"][kind]) / days))

	_table(lines, "Income and sinks: earned / spent per day (held at the end)", "Currency", names)
	for key: String in reports[0]["earned"]:
		_row(lines, key, reports, func(r: Dictionary) -> String:
			return "%s / %s (%d)" % [_number(float(r["earned"][key]) / days),
					_number(float(r["spent"].get(key, 0)) / days), r["held"][key]])

	_table(lines, "Campaign: first try (day, team level, win rate) > day won (defeats)", "Level",
			names)
	for key: String in levels:
		_row(lines, key, reports, func(r: Dictionary) -> String:
			if not r["levels"].has(key):
				return "-"
			var level: Dictionary = r["levels"][key]
			return "d%d, L%s, %d %% > %s (%d)" % [level["tried_day"],
					_number(level["team_level"]), roundi(level["win_rate"] * 100),
					"d%d" % level["won_day"] if level["won_day"] > 0 else "never",
					level["losses"]])

	_table(lines, "Well: days lost on a floor", "Floor", names)
	for key: int in floors:
		_row(lines, str(key), reports, func(r: Dictionary) -> String:
			return str(r["well"].get(key, "-")))
	return "\n".join(lines) + "\n"


## Per region the levels lost at the first try, then each Guardian: win rate at the first try and
## share of the placements that win (#737). Nearly all or nearly none: the placement is moot.
func _regions(reports: Array, campaign: Campaign) -> String:
	var lines: PackedStringArray = []
	var names: Array = reports.map(func(report: Dictionary) -> String: return report["profile"])
	_table(lines, "Regions: levels lost at the first try (tried)", "Region", names)
	for region in campaign.regions():
		_row(lines, region, reports, func(r: Dictionary) -> String:
			var tried := 0
			var lost := 0
			for level_id: String in r["levels"]:
				if campaign.level(level_id)["region"] == region:
					tried += 1
					lost += int(r["levels"][level_id]["losses"] > 0)
			return "%d (%d)" % [lost, tried] if tried > 0 else "-")
	_table(lines, "Guardians: win rate at the first try / placements that win", "Level", names)
	for level_id in campaign.level_ids():
		if not campaign.level(level_id)["guardian"]:
			continue
		_row(lines, level_id, reports, func(r: Dictionary) -> String:
			if not r["placement"].has(level_id):
				return "-"
			var share: float = r["placement"][level_id]
			var moot := share >= MOOT_SHARE or share <= 1.0 - MOOT_SHARE
			return "%d %% / %d %%%s" % [roundi(r["levels"][level_id]["win_rate"] * 100),
					roundi(share * 100), " (placement does not matter)" if moot else ""])
	return "\n".join(lines) + "\n"


func _table(lines: PackedStringArray, title: String, first: String, names: Array) -> void:
	lines.append_array(["", "### " + title, "",
			"| %s | %s |" % [first, " | ".join(names)],
			"|%s" % " --- |".repeat(names.size() + 1)])


func _row(lines: PackedStringArray, label: String, reports: Array, cell: Callable) -> void:
	lines.append("| %s | %s |" % [label, " | ".join(reports.map(cell))])


func _number(value: Variant) -> String:
	if value is int or is_equal_approx(value, roundf(value)):
		return str(roundi(value))
	return "%.2f" % value
