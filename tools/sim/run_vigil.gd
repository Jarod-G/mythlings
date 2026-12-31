extends SceneTree
## Balance check of the Veillée (#1039): 200 runs of the starter team, a random power at each offer.
##   godot --headless -s res://tools/sim/run_vigil.gd -- [--runs=200] [--level=20]
## Target: 30 to 50 % of the runs finished, no power in more than 60 % of the wins.

const NOW := 1800000000


func _init() -> void:
	var options := {"--runs": "200", "--level": "20"}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.split("=", true, 1)
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	var loader := DataLoader.new()
	var vigil := Vigil.load_from(loader)
	var starter: Array = []
	for row: Dictionary in loader.load_table("starter_team").values():
		starter.append({"monster_id": row["id"], "row": row["row"], "col": row["col"]})
	if not loader.errors.is_empty():
		printerr("\n".join(loader.errors))
		quit(1)
		return
	var runs := int(options["--runs"])
	var wins := 0
	var in_wins := {}
	var reached := []
	reached.resize(vigil.fight_count() + 1)
	reached.fill(0)
	for i in runs:
		var state := _state(starter, int(options["--level"]))
		var rng := Rng.new(i)
		if not vigil.start(state, starter, i, NOW).is_empty():
			printerr("cannot start")
			quit(1)
			return
		var won := 0
		var powers := {}
		while not vigil.run(state).is_empty():
			var offer: Array = vigil.run(state)["offer"]
			if not offer.is_empty():
				var id: String = rng.pick(offer)
				powers[id] = true
				vigil.choose(state, id, NOW)
				continue
			if vigil.fight(state, "2027-01-01", NOW)["won"]:
				won += 1
		reached[won] += 1
		if won == vigil.fight_count():
			wins += 1
			for id: String in powers:
				in_wins[id] = in_wins.get(id, 0) + 1
	print("finished: %d / %d (%.0f %%)" % [wins, runs, 100.0 * wins / runs])
	print("fights won per run (0..%d): %s" % [vigil.fight_count(), reached])
	for id in vigil.power_ids():
		print("  %-16s %.0f %% of the wins" % [id, 100.0 * in_wins.get(id, 0) / maxi(wins, 1)])
	quit(0)


## A player who has just won dunes_10, the starter team at `level`.
static func _state(starter: Array, level: int) -> PlayerState:
	var state := PlayerState.new_game(NOW)
	state.grant_starter_team(starter, NOW)
	var data := state.to_dict()
	for id: String in data["monsters"]:
		data["monsters"][id]["level"] = level
	for i in 10:
		data["campaign"]["stars"]["dunes_%02d" % (i + 1)] = 3
	return PlayerState.from_dict(data)
