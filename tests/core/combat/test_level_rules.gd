extends GutTest
## The level rules in the engine (C1 version 9, #1041).

const IDS := ["ember_fox", "granite_ram", "reef_hippocamp", "moss_toad", "tupilaq"]

var engine: CombatEngine


func before_each() -> void:
	engine = CombatEngine.load_from(DataLoader.new())


func _spec(rule: String, value: int, size := 5) -> Dictionary:
	var player := []
	for i in size:
		player.append({"monster_id": IDS[i], "level": 10, "row": i / 3, "col": i % 3})
	var enemy := []
	for i in 5:
		enemy.append({"monster_id": "granite_ram", "level": 10, "row": i / 3, "col": i % 3})
	return {"version": 9, "mode": "tower", "seed": 3, "rule": {"id": rule, "value": value},
			"teams": {"player": player, "enemy": enemy}}


func _fight(input: Dictionary) -> Array:
	var combat_log := engine.simulate(input)
	assert_eq(engine.errors, PackedStringArray())
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, 60.0), PackedStringArray())
	assert_eq(engine.simulate(input), combat_log, "deterministic")
	return combat_log.get("events", [])


func _of(events: Array, type: String) -> Array:
	return events.filter(func(event: Dictionary) -> bool: return event["type"] == type)


func test_wind_swaps_the_player_rows() -> void:
	var events := _fight(_spec("wind", 10))
	var winds := _of(events, "wind")
	assert_gt(winds.size(), 0)
	assert_eq(winds[0]["t"], 10.0)
	for ref: Dictionary in winds[0]["targets"]:
		var i := int((ref["uid"] as String).substr(1))
		assert_eq(ref["side"], "player")
		assert_eq(int(ref["row"]), 1 - i / 3)


func test_a_hidden_enemy_is_not_targeted_before_it_shows() -> void:
	var events := _fight(_spec("hidden", 12))
	assert_eq(_of(events, "hide")[0]["targets"][0]["uid"], "e4")
	var reveal: Dictionary = _of(events, "reveal")[0]
	assert_lte(reveal["t"], 12.0)
	for event: Dictionary in events.slice(0, events.find(reveal)):
		if event["type"] in ["damage", "status"] and event["actor"] != null and event["actor"]["side"] == "player":
			assert_ne(event["targets"][0]["uid"], "e4")


func test_an_area_hit_reveals_the_hidden_enemy_early() -> void:
	var input := _spec("hidden", 60)
	input["teams"]["player"][0] = {"monster_id": "fafnir_wyrm", "level": 40, "row": 0, "col": 0}
	for unit: Dictionary in input["teams"]["enemy"]:
		unit["level"] = 30
	var events := _fight(input)
	assert_lt(_of(events, "reveal")[0]["t"], 60.0)


func test_a_bridge_takes_three_units() -> void:
	assert_eq(_of(_fight(_spec("bridge", 3, 3)), "spawn").size(), 8)
	assert_eq(engine.simulate(_spec("bridge", 3, 4)), {})


func test_a_rule_needs_version_9() -> void:
	var input := _spec("wind", 10)
	input["version"] = 7
	assert_eq(engine.simulate(input), {})
	assert_eq(engine.simulate(_spec("flood", 10)), {})
