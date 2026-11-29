extends SceneTree
## Headless command of the economy simulator (E9-3):
##   godot --headless -s res://tools/balance/run_economy.gd
## Prints one CSV row per play profile. Exit code 0 on success, 1 on a data error.

const COLUMNS: Array[String] = ["id", "minutes_per_day", "days", "target_min_days",
		"target_max_days", "verdict", "power", "level", "stars", "relic_plus"]


func _init() -> void:
	var loader := DataLoader.new()
	var simulator := EconomySimulator.load_from(loader)
	if not loader.errors.is_empty():
		for error in loader.errors:
			printerr(error)
		quit(1)
		return
	print(",".join(COLUMNS))
	for row: Dictionary in simulator.run():
		print(",".join(COLUMNS.map(func(column: String) -> String:
			var value: Variant = row[column]
			return "%.3f" % value if value is float else str(value))))
	quit()
