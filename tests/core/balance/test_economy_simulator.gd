extends GutTest
## E9-3: days each play profile needs to reach the power target, against the GDD §6 targets.

var loader: DataLoader
var sim: EconomySimulator


func before_each() -> void:
	loader = DataLoader.new()
	sim = EconomySimulator.load_from(loader)


func test_the_three_gdd_profiles_and_targets_come_from_data() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var rows := sim.profiles().map(func(p: Dictionary) -> Array:
		return [p["minutes_per_day"], p["target_min_days"], p["target_max_days"]])
	assert_eq(rows, [[90, 75, 105], [45, 120, 150], [20, 210, 240]])
	assert_almost_eq(sim.power_target, 0.95, 0.0001)


func test_verdicts_compare_with_the_target_range() -> void:
	assert_eq(EconomySimulator.verdict(74, 75, 105), "faster")
	assert_eq(EconomySimulator.verdict(75, 75, 105), "on_target")
	assert_eq(EconomySimulator.verdict(105, 75, 105), "on_target")
	assert_eq(EconomySimulator.verdict(106, 75, 105), "slower")
	assert_eq(EconomySimulator.verdict(0, 75, 105), "not_reached")


func test_the_ci_check_lists_every_profile_off_target() -> void:
	var row := {"id": "regular", "minutes_per_day": 90, "days": 92, "target_min_days": 75,
			"target_max_days": 105, "verdict": "on_target"}
	assert_true(EconomySimulator.off_target([row]).is_empty())
	var late := row.duplicate()
	late["days"] = 130
	late["verdict"] = "slower"
	var never := row.duplicate()
	never["days"] = 0
	never["verdict"] = "not_reached"
	var lines := EconomySimulator.off_target([row, late, never])
	assert_eq(lines.size(), 2)
	assert_string_contains(lines[0], "slower")
	assert_string_contains(lines[1], "not_reached")


func test_a_low_target_is_reached_early() -> void:
	sim.power_target = 0.3
	var row := sim.run_profile(sim.profiles()[0])
	assert_between(row["days"], 1, 60)
	assert_eq(row["verdict"], "faster")


func test_a_target_out_of_reach_is_flagged() -> void:
	sim.max_days = 3
	var row := sim.run_profile(sim.profiles()[2])
	assert_eq([row["days"], row["verdict"]], [0, "not_reached"])
	assert_between(row["power"], 0.0, 0.95)


func test_more_play_gives_more_power_and_runs_repeat() -> void:
	sim.max_days = 3
	var rows := sim.run()
	assert_eq(rows.size(), 3)
	assert_gt(rows[0]["power"], rows[2]["power"])
	assert_gt(rows[0]["level"], 1.0)
	assert_eq(sim.run(), rows)


func test_rates_are_read_from_data() -> void:
	sim.max_days = 30
	var normal: float = sim.run_profile(sim.profiles()[2])["power"]
	sim.fight_minutes = 1000.0
	sim.sweep_minutes = 1000.0
	assert_lt(sim.run_profile(sim.profiles()[2])["power"], normal)


## E13-3: the shipped data keeps every profile inside its pacing target (#370).
func test_the_shipped_data_is_on_target_for_every_profile() -> void:
	var loader := DataLoader.new()
	for row: Dictionary in EconomySimulator.load_from(loader).run():
		assert_eq(row["verdict"], "on_target", "%s: %d days" % [row["id"], row["days"]])
	assert_eq(loader.errors, PackedStringArray())
