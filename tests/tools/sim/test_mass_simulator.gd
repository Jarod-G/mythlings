extends GutTest
## E9-1: many fights without display, from teams and seeds, exported as CSV with the damage of each
## monster, using only the core, identical from one run to the next.

const EXAMPLE_SPEC := "res://tools/sim/example_spec.json"


func _units(ids: Array, source := "monsters") -> Array:
	var units := []
	for i in ids.size():
		units.append({"monster_id": ids[i], "source": source, "level": 1, "row": i / 3, "col": i % 3})
	return units


func _spec(seeds: Variant = {"first": 1, "count": 3}, mode := "tower") -> Dictionary:
	return {"seeds": seeds, "matchups": [{
		"name": "foxes", "mode": mode,
		"player": _units(["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]),
		"enemy": _units(["hollow_slime", "hollow_slime"], "enemies"),
	}]}


func _run(spec: Dictionary) -> Array[PackedStringArray]:
	var simulator := MassSimulator.load_from(DataLoader.new())
	var rows: Array[PackedStringArray] = []
	var ok := simulator.run(spec, func(row: PackedStringArray) -> void: rows.append(row))
	assert_eq(simulator.errors, PackedStringArray())
	assert_true(ok)
	return rows


func _column(rows: Array[PackedStringArray], name: String, row: int) -> String:
	return rows[row][rows[0].find(name)]


func test_one_header_then_one_row_per_matchup_and_seed() -> void:
	var spec := _spec()
	spec["matchups"].append(spec["matchups"][0].duplicate(true))
	spec["matchups"][1]["name"] = "again"
	var rows := _run(spec)
	assert_eq(rows.size(), 7)
	for row in rows:
		assert_eq(row.size(), rows[0].size())
	assert_eq(_column(rows, "matchup", 4), "again")
	assert_eq([_column(rows, "seed", 1), _column(rows, "seed", 3)], ["1", "3"])


func test_columns_hold_teams_winner_and_duration() -> void:
	var rows := _run(_spec([42]))
	assert_eq(_column(rows, "seed", 1), "42")
	assert_eq(_column(rows, "winner", 1), "player")
	assert_eq(_column(rows, "reason", 1), "all_ko")
	assert_gt(float(_column(rows, "duration", 1)), 0.0)
	assert_string_starts_with(_column(rows, "player_team", 1), "ember_fox@1:0.0|tide_sprite@1:0.1|")
	assert_eq(_column(rows, "enemy_team", 1), "hollow_slime@1:0.0|hollow_slime@1:0.1")


func test_damage_is_what_each_monster_removed_without_overkill() -> void:
	var spec := _spec([1])
	spec["matchups"][0]["enemy"] = _units(["hollow_slime"], "enemies")  # alone: no synergy heal
	var rows := _run(spec)
	var dealt := 0
	for i in 5:
		dealt += int(_column(rows, "p%d_damage" % i, 1))
	var slime: int = DataLoader.new().load_table("enemies")["hollow_slime"]["hp"]
	assert_eq(dealt, slime, "the slime dies, nothing is counted past its HP")
	assert_ne(_column(rows, "e0_damage", 1), "")
	assert_eq(_column(rows, "e1_damage", 1), "", "no second enemy")


func test_damage_counts_shields_and_healed_hp_but_not_overkill() -> void:
	var foe := [{"uid": "e0"}]
	var me := {"uid": "p0"}
	var events := [
		{"type": "spawn", "actor": me, "targets": [], "hp": 100},
		{"type": "spawn", "actor": foe[0], "targets": [], "hp": 100},
		{"type": "damage", "actor": me, "targets": foe, "amount": 50, "absorbed": 20, "hp": 70},
		{"type": "heal", "actor": null, "targets": foe, "hp": 90},
		{"type": "damage", "actor": me, "targets": foe, "amount": 500, "absorbed": 0, "hp": 0},
	]
	assert_eq(MassSimulator.damage_dealt(events), {"p0": 140, "e0": 0})


func test_boss_mode_damage_matches_the_score() -> void:
	var spec := _spec([5], "boss")
	spec["matchups"][0]["enemy"] = _units(["cinder_titan"], "enemies")
	var rows := _run(spec)
	var dealt := 0
	for i in 5:
		dealt += int(_column(rows, "p%d_damage" % i, 1))
	assert_eq(_column(rows, "score", 1), str(dealt))


func test_two_runs_give_the_same_csv() -> void:
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EXAMPLE_SPEC))
	spec["seeds"] = {"first": 1, "count": 5}
	assert_eq(_run(spec), _run(spec))


func test_a_matchup_may_have_its_own_seeds_and_orders() -> void:
	var spec := _spec()
	spec["matchups"][0]["seeds"] = [9]
	spec["matchups"][0]["player"][0]["orders"] = {"target": "weakest"}
	var rows := _run(spec)
	assert_eq(rows.size(), 2)
	assert_string_contains(_column(rows, "player_team", 1), "ember_fox@1:0.0[target=weakest]|")


func test_bad_specs_are_reported() -> void:
	var bad: Array[Dictionary] = [{}, _spec([]), _spec({"first": 1, "count": 0}), _spec("ten")]
	var unknown := _spec()
	unknown["matchups"][0]["player"][0]["monster_id"] = "nobody"
	bad.append(unknown)
	for spec in bad:
		var simulator := MassSimulator.load_from(DataLoader.new())
		assert_false(simulator.run(spec, func(_row: PackedStringArray) -> void: pass), str(spec).left(60))
		assert_gt(simulator.errors.size(), 0)


func test_csv_fields_are_quoted_when_needed() -> void:
	assert_eq(MassSimulator.csv_line(PackedStringArray(["a", "b,c", "d\"e"])), 'a,"b,c","d""e"')
