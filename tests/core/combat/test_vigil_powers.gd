extends GutTest
## The Veillée powers in the engine (C1 version 8, #1039).

var engine: CombatEngine


func before_each() -> void:
	engine = CombatEngine.load_from(DataLoader.new())


func _spec(powers: Array, level := 10, health := 1000) -> Dictionary:
	var player := []
	var ids := ["ember_fox", "granite_ram", "reef_hippocamp", "moss_toad", "tupilaq"]
	for i in ids.size():
		player.append({"monster_id": ids[i], "level": level, "row": i / 3, "col": i % 3,
				"health": health})
	var enemy := []
	for i in 5:
		enemy.append({"monster_id": "granite_ram", "level": 10, "row": i / 3, "col": i % 3})
	return {"version": 8, "mode": "tower", "seed": 3, "vigil": powers,
			"teams": {"player": player, "enemy": enemy}}


func _fight(input: Dictionary) -> Array:
	var combat_log := engine.simulate(input)
	assert_eq(engine.errors, PackedStringArray())
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, 60.0), PackedStringArray())
	assert_eq(engine.simulate(input), combat_log, "deterministic")
	return combat_log.get("events", [])


func _causes(events: Array, type: String) -> int:
	return events.filter(func(event: Dictionary) -> bool:
		return event["type"] == type and event.get("cause", event.get("reason")) == "vigil").size()


func test_health_and_stat_powers_show_at_spawn() -> void:
	var plain: Dictionary = _fight(_spec([], 10, 500))[0]
	var strong: Dictionary = _fight(_spec([{"effect": "hp", "value": 500}], 10, 500))[0]
	assert_eq(plain["hp"], plain["max_hp"] / 2)
	assert_eq(strong["max_hp"], (plain["max_hp"] * 1500 + 500) / 1000)


func test_powers_only_touch_the_player() -> void:
	var events := _fight(_spec([{"effect": "all_stats", "value": 500}]))
	var plain := _fight(_spec([]))
	assert_eq(events[5]["max_hp"], plain[5]["max_hp"])


func test_rule_powers_act() -> void:
	for case: Array in [["burn", "damage", 10], ["splash", "damage", 10],
			["ultimate_share", "energy", 10], ["lifesteal", "heal", 10], ["death_heal", "heal", 8],
			["death_energy", "energy", 2, 10], ["cheat_death", "heal", 2, 10]]:
		var health: int = case[3] if case.size() > 3 else 1000
		var events := _fight(_spec([{"effect": case[0], "value": 100}], case[2], health))
		assert_gt(_causes(events, case[1]), 0, case[0])


func test_double_ultimate_hits_twice() -> void:
	var count := func(events: Array) -> int:
		return events.filter(func(event: Dictionary) -> bool:
			return event["type"] in ["damage", "heal", "shield"] and event["cause"] == "ultimate").size()
	var once: int = count.call(_fight(_spec([], 30)))
	var twice: int = count.call(_fight(_spec([{"effect": "double_ultimate", "value": 1000}], 30)))
	assert_gt(twice, once)


func test_vigil_needs_version_8() -> void:
	var input := _spec([{"effect": "atk", "value": 100}])
	input["version"] = 7
	assert_eq(engine.simulate(input), {})
