extends SceneTree
## Balance check of the level rules (#1041): on each level with a rule, the reference team of the
## region, at the level's enemy level without the rule, must lose with its default placement and win
## with at least 3 others.
##   godot --headless -s res://tools/sim/run_level_rules.gd -- [--search]
## `--search` prints, per level, the highest `enemy_level` of `level_rules.csv` that does it.


func _init() -> void:
	var loader := DataLoader.new()
	var check := LevelRuleCheck.load_from(loader)
	if not loader.errors.is_empty():
		printerr("\n".join(loader.errors))
		quit(1)
		return
	var failed := 0
	for level_id in check.level_ids():
		if "--search" in OS.get_cmdline_user_args():
			print("%s %d" % [level_id, check.search(level_id)])
			continue
		var found := check.check(level_id, check.enemy_level(level_id))
		failed += 0 if found["ok"] else 1
		print("%-15s default %s, %d other winning placements%s" % [level_id,
				"wins" if found["default_wins"] else "loses", found["wins"],
				"" if found["ok"] else "  <-- KO"])
	quit(1 if failed > 0 else 0)
