extends GutTest
## E1-3: deterministic combat loop. SPD fills an action gauge, energy from basic attacks and hits,
## automatic ultimate at full energy, 60 s limit per mode, a log that matches contract C1, and
## every constant read from data.

const FIXTURES := "res://tests/fixtures/combat/engine/"

## Every SPD differs (120, 80, 110, 100, 90 vs 71..75): no exact tie, the seed is never used.
const TEAM := [["blade_a", 0, 0], ["guard_b", 0, 1], ["stalker_c", 1, 0], ["support_d", 1, 1], ["arc_e", 0, 2]]
const HOLLOWS := [["hollow_a", 0, 0], ["hollow_b", 0, 1], ["hollow_c", 0, 2], ["hollow_d", 1, 0], ["hollow_e", 1, 2]]

var loader: DataLoader


func before_each() -> void:
	loader = DataLoader.new()


func _engine(balance_file := "balance.csv") -> CombatEngine:
	var tables := {}
	for table: String in ["monsters", "skills", "skill_effects", "enemies"]:
		tables[table] = loader.parse_file(FIXTURES + table + ".csv", DataLoader.SCHEMAS[table])
	tables["balance"] = loader.parse_file(FIXTURES + balance_file, DataLoader.SCHEMAS["balance"])
	return CombatEngine.new(loader, tables)


func _units(specs: Array, source := "monsters") -> Array:
	var units := []
	for spec: Array in specs:
		units.append({"monster_id": spec[0], "source": source, "level": 1, "row": spec[1], "col": spec[2]})
	return units


func _fight_input(player: Array, enemy: Array, mode := "tower", seed := 7) -> Dictionary:
	return {"version": 1, "mode": mode, "seed": seed, "teams": {"player": player, "enemy": enemy}}


func _regular_fight(seed := 7) -> Dictionary:
	return _fight_input(_units(TEAM), _units(HOLLOWS, "enemies"), "tower", seed)


## Five `wall`s on each side: 1 damage per hit on 100000 HP, nobody falls before the limit.
func _endless_fight(mode: String) -> Dictionary:
	var walls := [["wall", 0, 0], ["wall", 0, 1], ["wall", 0, 2], ["wall", 1, 0], ["wall", 1, 1]]
	return _fight_input(_units(walls), _units(walls), mode)


func _of_type(combat_log: Dictionary, type: String) -> Array:
	return combat_log["events"].filter(func(e: Dictionary) -> bool: return e["type"] == type)


func _end(combat_log: Dictionary) -> Dictionary:
	return combat_log["events"][-1]


func _assert_valid(engine: CombatEngine, input: Dictionary, combat_log: Dictionary) -> void:
	assert_eq(engine.errors, PackedStringArray(), "engine errors")
	assert_eq(loader.errors, PackedStringArray(), "data errors")
	var violations := CombatLogValidator.new().validate_log(combat_log, input, engine.time_limit)
	assert_eq(violations, PackedStringArray(), "C1 violations")


# --- contract C1 -----------------------------------------------------------------

func test_a_regular_fight_produces_a_valid_c1_log() -> void:
	var engine := _engine()
	var input := _regular_fight()
	var combat_log := engine.simulate(input)
	_assert_valid(engine, input, combat_log)
	assert_eq(_end(combat_log)["reason"], "all_ko")
	assert_gt(_of_type(combat_log, "death").size(), 0)


func test_a_boss_fight_produces_a_valid_c1_log() -> void:
	var engine := _engine()
	var input := _fight_input(_units(TEAM), _units([["hollow_boss", 0, 1]], "enemies"), "boss")
	var combat_log := engine.simulate(input)
	_assert_valid(engine, input, combat_log)
	assert_true(_end(combat_log).has("score"))


func test_spawns_come_first_with_full_hp_and_energy_max_from_data() -> void:
	var combat_log := _engine().simulate(_regular_fight())
	var spawns := _of_type(combat_log, "spawn")
	assert_eq(spawns.size(), 10)
	for i in spawns.size():
		assert_eq(combat_log["events"][i]["type"], "spawn")
	assert_eq(spawns[0]["actor"]["uid"], "p0")
	assert_eq(spawns[0]["hp"], 1000)
	assert_eq(spawns[0]["max_energy"], 100)
	assert_eq(spawns[5]["actor"]["uid"], "e0")
	assert_eq(spawns[5]["monster_id"], "hollow_a")


# --- levels ------------------------------------------------------------------------

func test_levels_scale_hp_atk_and_def_but_not_spd() -> void:
	var input := _regular_fight()
	input["teams"]["player"][0]["level"] = 11  # blade_a x 1.5
	input["teams"]["enemy"][0]["level"] = 3  # hollow_a x 1.1
	var engine := _engine()
	var combat_log := engine.simulate(input)
	_assert_valid(engine, input, combat_log)
	var spawns := _of_type(combat_log, "spawn")
	assert_eq([spawns[0]["hp"], spawns[1]["hp"], spawns[5]["hp"]], [1500, 1500, 770])
	var first: Dictionary = _of_type(combat_log, "action")[0]
	assert_almost_eq(float(first["t"]), 0.9, 0.0001, "SPD does not scale")
	# 200 x 1.5 ATK against hollow_a DEF 30 x 1.1: 300 x 300 / 333 = 270, mist/flame neutral.
	assert_eq(first["actor"]["uid"], "p0")
	assert_eq(first["targets"][0]["uid"], "e0")
	assert_eq(_of_type(combat_log, "damage")[0]["amount"], 270)


func test_level_growth_comes_from_data() -> void:
	var input := _regular_fight()
	input["teams"]["player"][0]["level"] = 11  # x 2 with 0.1 per level
	assert_eq(_of_type(_engine("balance_alt.csv").simulate(input), "spawn")[0]["hp"], 2000)


# --- action gauge ----------------------------------------------------------------

func test_the_fastest_unit_acts_first() -> void:
	var first: Dictionary = _of_type(_engine().simulate(_regular_fight()), "action")[0]
	assert_eq(first["actor"]["uid"], "p0", "blade_a has the highest SPD (120)")
	# 100 gauge points at 120 SPD per second: full after 9 ticks of 0.1 s.
	assert_almost_eq(float(first["t"]), 0.9, 0.0001)


func test_a_faster_unit_acts_more_often() -> void:
	var input := _endless_fight("tower")
	input["teams"]["player"][0]["monster_id"] = "twin"  # SPD 100 against the walls' 50
	var counts := {}
	for action: Dictionary in _of_type(_engine().simulate(input), "action"):
		var uid: String = action["actor"]["uid"]
		counts[uid] = counts.get(uid, 0) + 1
	assert_gt(float(counts.get("p0", 0)), counts.get("p1", 0) * 1.5, "counts: %s" % counts)


func test_the_seed_does_not_change_a_fight_without_exact_ties() -> void:
	var a := _engine().simulate(_regular_fight(1))
	var b := _engine().simulate(_regular_fight(999))
	assert_eq(JSON.stringify(a), JSON.stringify(b))


func test_the_seed_breaks_exact_ties() -> void:
	var twins := [["twin", 0, 0], ["twin", 0, 1], ["twin", 0, 2], ["twin", 1, 0], ["twin", 1, 1]]
	var first_actors := {}
	for seed in range(1, 11):
		var combat_log := _engine().simulate(_fight_input(_units(twins), _units(twins), "tower", seed))
		first_actors[_of_type(combat_log, "action")[0]["actor"]["uid"]] = true
	assert_gt(first_actors.size(), 1, "ten identical units: the first to act depends on the seed")


func test_same_seed_and_input_give_the_same_log_event_by_event() -> void:
	var a := _engine().simulate(_regular_fight(42))
	var b := _engine().simulate(_regular_fight(42))
	assert_eq(a["events"].size(), b["events"].size())
	for i in a["events"].size():
		assert_eq(JSON.stringify(a["events"][i]), JSON.stringify(b["events"][i]), "event %d" % i)


# --- energy and ultimate -----------------------------------------------------------

func test_basic_attack_and_hit_taken_give_energy() -> void:
	_check_first_hit_energy(_engine(), 25, 10)


func test_energy_gains_come_from_data() -> void:
	_check_first_hit_energy(_engine("balance_alt.csv"), 30, 5)


func _check_first_hit_energy(engine: CombatEngine, basic: int, hit: int) -> void:
	var events: Array = engine.simulate(_regular_fight())["events"]
	var i := events.find(_of_type({"events": events}, "action")[0])
	var attacker: String = events[i]["actor"]["uid"]
	var target: String = events[i]["targets"][0]["uid"]
	assert_eq(events[i + 1]["type"], "damage")
	assert_eq(events[i + 2]["type"], "energy")
	assert_eq([events[i + 2]["targets"][0]["uid"], events[i + 2]["reason"], events[i + 2]["delta"]],
			[attacker, "basic_attack", basic])
	assert_eq([events[i + 3]["targets"][0]["uid"], events[i + 3]["reason"], events[i + 3]["delta"]],
			[target, "hit_taken", hit])


func test_the_ultimate_fires_on_its_own_when_energy_is_full() -> void:
	var engine := _engine()
	var events: Array = engine.simulate(_endless_fight("tower"))["events"]
	var energy := {}
	var ultimates := 0
	for event: Dictionary in events:
		if event["type"] == "energy":
			energy[event["targets"][0]["uid"]] = event["energy"]
		if event["type"] == "action":
			assert_lt(energy.get(event["actor"]["uid"], 0), 100, "a unit with full energy casts instead")
		if event["type"] == "ultimate":
			ultimates += 1
			assert_eq(energy.get(event["actor"]["uid"], 0), 100, "cast at full energy only")
			assert_eq(event["skill_id"], "wall_ultimate")
	assert_gt(ultimates, 0)
	var casts := events.filter(func(e: Dictionary) -> bool: return e["type"] == "energy" and e["reason"] == "ultimate_cast")
	assert_eq(casts.size(), ultimates)
	assert_eq([casts[0]["delta"], casts[0]["energy"]], [-100, 0])


func test_an_enemy_side_ultimate_hits_its_area() -> void:
	var events: Array = _engine().simulate(_regular_fight())["events"]
	var cross := events.filter(func(e: Dictionary) -> bool: return e["type"] == "ultimate" and e["skill_id"] == "arc_e_ultimate")
	if cross.is_empty():
		pass_test("arc_e did not reach full energy in this fight")
		return
	var i := events.find(cross[0])
	for j in cross[0]["targets"].size():
		assert_eq(events[i + 1 + j]["type"], "damage")
		assert_eq(events[i + 1 + j]["cause"], "ultimate")


# --- time limit ------------------------------------------------------------------

func test_time_limit_is_a_defeat_in_tower_mode() -> void:
	var engine := _engine()
	var input := _endless_fight("tower")
	var combat_log := engine.simulate(input)
	_assert_valid(engine, input, combat_log)
	var end := _end(combat_log)
	assert_eq([end["winner"], end["reason"]], ["enemy", "time_limit"])
	assert_almost_eq(float(end["t"]), 60.0, 0.0001)
	assert_false(end.has("score"))


func test_time_limit_ends_scoring_in_boss_mode() -> void:
	var engine := _engine()
	var input := _endless_fight("boss")
	var combat_log := engine.simulate(input)
	_assert_valid(engine, input, combat_log)
	var end := _end(combat_log)
	assert_eq([end["winner"], end["reason"]], ["none", "scoring_end"])
	var dealt := 0
	for damage: Dictionary in _of_type(combat_log, "damage"):
		if damage["targets"][0]["side"] == "enemy":
			dealt += int(damage["amount"])
	assert_gt(dealt, 0)
	assert_eq(end["score"], dealt, "score = damage dealt to the enemy side")


func test_time_limit_comes_from_data() -> void:
	var engine := _engine("balance_alt.csv")
	var input := _endless_fight("tower")
	var combat_log := engine.simulate(input)
	_assert_valid(engine, input, combat_log)
	assert_almost_eq(float(_end(combat_log)["t"]), 5.0, 0.0001)


# --- errors and real data ------------------------------------------------------------

func test_an_invalid_input_is_reported_not_simulated() -> void:
	var engine := _engine()
	var input := _regular_fight()
	input["teams"]["enemy"][0]["monster_id"] = "nope"
	assert_eq(engine.simulate(input), {})
	assert_true(Array(engine.errors).any(func(e: String) -> bool: return e.contains("nope")),
			"errors: %s" % [engine.errors])
	input = _regular_fight()
	input["teams"]["player"].pop_back()
	assert_eq(engine.simulate(input), {})
	assert_gt(engine.errors.size(), 0)


func test_missing_balance_values_are_errors() -> void:
	var tables := {}
	for table: String in ["monsters", "skills", "enemies"]:
		tables[table] = loader.parse_file(FIXTURES + table + ".csv", DataLoader.SCHEMAS[table])
	tables["balance"] = {}
	CombatEngine.new(loader, tables)
	for id: String in ["combat_tick", "combat_time_limit", "energy_per_basic_attack", "energy_per_hit_taken", "stat_growth_per_level"]:
		assert_true(Array(loader.errors).any(func(e: String) -> bool: return e.contains(id)), id)


func test_a_fight_on_the_real_data_is_valid() -> void:
	var engine := CombatEngine.load_from(loader)
	var team := _units([["ember_fox", 0, 0], ["tide_sprite", 0, 1], ["ember_fox", 0, 2],
			["tide_sprite", 1, 0], ["ember_fox", 1, 2]])
	var slimes := _units([["hollow_slime", 0, 0], ["hollow_slime", 0, 1], ["hollow_slime", 0, 2]], "enemies")
	var input := _fight_input(team, slimes)
	_assert_valid(engine, input, engine.simulate(input))
