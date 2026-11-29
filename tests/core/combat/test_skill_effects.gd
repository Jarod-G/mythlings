extends GutTest
## E1-6: data-driven effects. Every effect comes from `skill_effects.csv` rows, emits its C1 events,
## and the whole log stays valid against contract C1.

const FIXTURES := "res://tests/fixtures/combat/engine/"
const WALLS := [["wall", 0, 0], ["wall", 0, 1], ["wall", 0, 2], ["wall", 1, 0], ["wall", 1, 1]]

var loader: DataLoader


func before_each() -> void:
	loader = DataLoader.new()


## Effects given as [skill_id, trigger, type, side, shape, value, duration].
func _engine(effects: Array) -> CombatEngine:
	var tables := {}
	for table: String in ["monsters", "skills", "enemies", "balance"]:
		tables[table] = loader.parse_file(FIXTURES + table + ".csv", DataLoader.SCHEMAS[table])
	var rows := {}
	for i in effects.size():
		var e: Array = effects[i]
		rows["effect_%d" % i] = {"id": "effect_%d" % i, "skill_id": e[0], "trigger": e[1], "type": e[2],
				"side": e[3], "shape": e[4], "value": float(e[5]), "duration": float(e[6])}
	tables["skill_effects"] = rows
	return CombatEngine.new(loader, tables)


## `lead` at player front left, followed by four walls.
func _fight(effects: Array, lead := "twin", enemy: Array = WALLS) -> Array:
	var player := [[lead, 0, 0], ["wall", 0, 1], ["wall", 0, 2], ["wall", 1, 0], ["wall", 1, 1]]
	var input := {"version": 1, "mode": "tower", "seed": 7,
			"teams": {"player": _units(player), "enemy": _units(enemy)}}
	var engine := _engine(effects)
	var combat_log := engine.simulate(input)
	assert_eq(loader.errors, PackedStringArray(), "data errors")
	assert_eq(engine.errors, PackedStringArray(), "engine errors")
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, engine.time_limit),
			PackedStringArray(), "C1 violations")
	return combat_log.get("events", [])


func _units(specs: Array) -> Array:
	var units := []
	for spec: Array in specs:
		units.append({"monster_id": spec[0], "level": 1, "row": spec[1], "col": spec[2]})
	return units


func _of(events: Array, type: String, cause := "") -> Array:
	return events.filter(func(e: Dictionary) -> bool:
		return e["type"] == type and (cause == "" or e.get("cause") == cause))


## The first ultimate of `uid` and the events it caused.
func _after_cast(events: Array, uid := "p0") -> Array:
	var cast: Array = []
	for event: Dictionary in events:
		if cast.is_empty():
			if event["type"] == "ultimate" and event["actor"]["uid"] == uid:
				cast.append(event)
		elif event["type"] in ["action", "ultimate", "end"] or event["t"] != cast[0]["t"]:
			break
		else:
			cast.append(event)
	return cast


func _uids(events: Array) -> Array:
	return events.map(func(e: Dictionary) -> String: return e["targets"][0]["uid"])


# --- damage ----------------------------------------------------------------------

func test_damage_scales_atk_by_the_value_and_the_type_chart() -> void:
	var events := _fight([["twin_ultimate", "cast", "damage", "enemy", "single", 3.0, 0]])
	var damage: Dictionary = _of(events, "damage", "ultimate")[0]
	# 150 ATK x 3 x 300 / 1300 = 103.8, mist against frost is neutral.
	assert_eq([damage["amount"], damage["effectiveness"]], [104, "neutral"])


func test_damage_covers_the_area_of_the_effect_row() -> void:
	var events := _fight([["twin_ultimate", "cast", "damage", "enemy", "line", 1.0, 0]])
	assert_eq(_uids(_of(_after_cast(events), "damage")), ["e0", "e1", "e2"])


func test_an_empty_side_and_shape_come_from_skills_csv() -> void:
	# skills.csv: blade_a_ultimate is enemy + line.
	var events := _fight([["blade_a_ultimate", "cast", "damage", "", "", 1.0, 0]], "blade_a")
	assert_eq(_after_cast(events)[0]["targets"].size(), 3)


# --- heal and shield ---------------------------------------------------------------

func test_heal_restores_atk_times_value_up_to_max_hp() -> void:
	var enemy := [["blade_a", 0, 0], ["wall", 0, 1], ["wall", 0, 2], ["wall", 1, 0], ["wall", 1, 1]]
	var events := _fight([["support_d_passive", "attack", "heal", "ally", "single", 0.5, 0]],
			"support_d", enemy)
	var heals := _of(events, "heal", "passive")
	assert_gt(heals.size(), 0)
	for heal: Dictionary in heals:
		assert_between(int(heal["amount"]), 1, 45, "90 ATK x 0.5, never above max HP")


func test_an_ally_single_effect_picks_the_lowest_hp_share() -> void:
	var enemy := [["blade_a", 0, 0], ["wall", 0, 1], ["wall", 0, 2], ["wall", 1, 0], ["wall", 1, 1]]
	var events := _fight([["support_d_passive", "attack", "heal", "ally", "single", 0.5, 0]],
			"support_d", enemy)
	# Only p0 (facing blade_a) takes real damage.
	assert_eq(_of(events, "heal")[0]["targets"][0]["uid"], "p0")


func test_a_start_shield_is_applied_at_t_0_and_absorbs_damage() -> void:
	var events := _fight([["wall_passive", "start", "shield", "ally", "self", 50.0, 0]])
	var shields := _of(events, "shield", "passive")
	assert_eq(shields.size(), 9, "every wall shields itself")
	assert_eq([shields[0]["t"], shields[0]["amount"], shields[0]["shield"]], [0.0, 50, 50])
	assert_true(_of(events, "damage").any(func(e: Dictionary) -> bool: return e["absorbed"] > 0))


# --- stun --------------------------------------------------------------------------

func test_a_stunned_unit_does_not_act_until_the_status_is_removed() -> void:
	var events := _fight([["twin_ultimate", "cast", "stun", "enemy", "single", 0, 3.0]])
	var apply: Dictionary = _of(events, "status")[0]
	assert_eq([apply["status"], apply["op"], apply["duration"], apply["targets"][0]["uid"]],
			["stun", "apply", 3.0, "e0"])
	var removes := _of(events, "status").filter(func(e: Dictionary) -> bool: return e["op"] == "remove")
	assert_gt(removes.size(), 0)
	assert_almost_eq(float(removes[0]["t"]), float(apply["t"]) + 3.0, 0.0001)
	assert_null(removes[0]["actor"])
	var acted := events.filter(func(e: Dictionary) -> bool:
		return e["type"] in ["action", "ultimate"] and e["actor"]["uid"] == "e0" \
				and e["t"] > apply["t"] and e["t"] < removes[0]["t"])
	assert_eq(acted, [])


func test_a_status_longer_than_the_fight_stays_until_the_end() -> void:
	var events := _fight([["wall_passive", "start", "stun", "enemy", "all", 0, 100.0]])
	assert_eq(_of(events, "action"), [], "everybody is stunned")
	assert_eq(events[-1]["reason"], "time_limit")


func test_a_status_ending_at_the_time_limit_is_removed_before_the_end() -> void:
	var events := _fight([["wall_passive", "start", "stun", "enemy", "all", 0, 60.0]])
	assert_eq([events[-2]["type"], events[-2]["op"], events[-2]["t"]], ["status", "remove", 60.0])


# --- taunt -------------------------------------------------------------------------

func test_taunt_draws_the_attacks_of_the_enemies_that_reach_it() -> void:
	var events := _fight([["guard_b_passive", "start", "taunt", "ally", "self", 0, 60.0]], "twin",
			[["wall", 0, 0], ["guard_b", 0, 2], ["wall", 0, 1], ["wall", 1, 0], ["wall", 1, 1]])
	# guard_b ends up falling: only the attacks made while it stands count.
	var fall := events.find(_of(events, "death")[0])
	assert_eq(events[fall]["actor"]["uid"], "e1", "the taunter takes every hit")
	var from_player := _of(events.slice(0, fall), "action").filter(
			func(e: Dictionary) -> bool: return e["actor"]["side"] == "player")
	assert_gt(from_player.size(), 0)
	for action: Dictionary in from_player:
		assert_eq(action["targets"][0]["uid"], "e1")


## First basic-attack target of `p0` under a target order, with guard_b at e1 taunting or not.
func _first_target_with_order(order: String, effects: Array, enemy: Array) -> String:
	var player := _units([["twin", 0, 0], ["wall", 0, 1], ["wall", 0, 2], ["wall", 1, 0], ["wall", 1, 1]])
	player[0]["orders"] = {"target": order}
	var input := {"version": 1, "mode": "tower", "seed": 7,
			"teams": {"player": player, "enemy": _units(enemy)}}
	for event: Dictionary in _engine(effects).simulate(input).get("events", []):
		if event["type"] == "action" and event["actor"]["uid"] == "p0":
			return event["targets"][0]["uid"]
	return ""


func test_a_reachable_taunt_beats_every_target_order() -> void:
	var taunt := [["guard_b_passive", "start", "taunt", "ally", "self", 0, 60.0]]
	# e1 is the taunter. Without it, each order has its own pick: e2 is the weakest (support_d),
	# e3 the only reachable back-row enemy and e2 the only Support.
	var enemy := [["wall", 0, 0], ["guard_b", 0, 1], ["support_d", 1, 2], ["wall", 1, 0]]
	for order: String in ["weakest", "back_row", "support"]:
		assert_eq(_first_target_with_order(order, [], enemy), "e2", "%s without a taunt" % order)
		assert_eq(_first_target_with_order(order, taunt, enemy), "e1", "%s with a taunt" % order)


func test_a_protected_taunt_leaves_the_target_order_alone() -> void:
	var taunt := [["guard_b_passive", "start", "taunt", "ally", "self", 0, 60.0]]
	var enemy := [["wall", 0, 0], ["guard_b", 1, 0], ["support_d", 1, 2]]
	assert_eq(_first_target_with_order("support", taunt, enemy), "e2")


func test_a_protected_taunt_cannot_pull_a_melee_attacker() -> void:
	var events := _fight([["guard_b_passive", "start", "taunt", "ally", "self", 0, 60.0]], "twin",
			[["wall", 0, 0], ["guard_b", 1, 0], ["wall", 0, 1], ["wall", 0, 2], ["wall", 1, 1]])
	var first: Dictionary = _of(events, "action").filter(
			func(e: Dictionary) -> bool: return e["actor"]["uid"] == "p0")[0]
	assert_eq(first["targets"][0]["uid"], "e0")


# --- energy drain --------------------------------------------------------------------

func test_energy_drain_removes_energy_after_the_hit_gain() -> void:
	var events := _fight([
		["twin_ultimate", "cast", "damage", "enemy", "single", 1.0, 0],
		["twin_ultimate", "cast", "energy_drain", "enemy", "single", 20, 0],
	])
	var energy := _of(_after_cast(events), "energy")
	assert_eq(energy.map(func(e: Dictionary) -> String: return e["reason"]),
			["ultimate_cast", "hit_taken", "drain"])
	assert_eq([energy[2]["delta"], energy[2]["targets"][0]["uid"]], [-20, "e0"])


func test_draining_an_empty_gauge_emits_nothing() -> void:
	var events := _fight([["wall_passive", "start", "energy_drain", "enemy", "all", 20, 0]])
	assert_eq(_of(events, "energy").filter(func(e: Dictionary) -> bool: return e["reason"] == "drain"), [])


# --- several effects, KO, determinism ------------------------------------------------

func test_effects_skip_a_unit_knocked_out_by_the_same_skill() -> void:
	var events := _fight([
		["twin_ultimate", "cast", "damage", "enemy", "single", 100.0, 0],
		["twin_ultimate", "cast", "stun", "enemy", "single", 0, 2.0],
	], "twin", [["support_d", 0, 0], ["wall", 0, 1], ["wall", 0, 2], ["wall", 1, 0], ["wall", 1, 1]])
	var cast := _after_cast(events)
	assert_eq(_of(cast, "death").size(), 1)
	assert_eq(_of(cast, "status"), [])


func test_a_start_effect_can_end_the_fight() -> void:
	var events := _fight([["twin_passive", "start", "damage", "enemy", "all", 100.0, 0]], "twin",
			[["support_d", 0, 0]])
	assert_eq([events[-1]["reason"], events[-1]["t"]], ["all_ko", 0.0])


func test_same_input_gives_the_same_log() -> void:
	var effects := [["twin_ultimate", "cast", "stun", "enemy", "line", 0, 1.5],
			["wall_passive", "attack", "shield", "ally", "adjacent", 20.0, 0]]
	assert_eq(JSON.stringify(_fight(effects)), JSON.stringify(_fight(effects)))


# --- data ----------------------------------------------------------------------------

func test_bad_effect_rows_are_reported() -> void:
	var bad := {
		"unknown skill": ["nope", "cast", "damage", "enemy", "single", 1.0, 0],
		"trigger": ["twin_ultimate", "attack", "damage", "enemy", "single", 1.0, 0],
		"type": ["twin_ultimate", "cast", "explode", "enemy", "single", 1.0, 0],
		"side": ["twin_ultimate", "cast", "damage", "both", "single", 1.0, 0],
		"shape": ["twin_ultimate", "cast", "damage", "enemy", "ring", 1.0, 0],
		"value": ["twin_ultimate", "cast", "damage", "enemy", "single", 0, 0],
		"duration": ["twin_ultimate", "cast", "stun", "enemy", "single", 0, 0],
	}
	for problem: String in bad:
		loader.errors.clear()
		_engine([bad[problem]])
		assert_eq(loader.errors.size(), 1, problem)
		assert_string_contains("".join(loader.errors), problem)


func test_the_real_data_gives_every_skill_an_effect() -> void:
	var skills := loader.load_table("skills")
	var effects := SkillEffects.new(loader, loader.load_table("skill_effects"), skills)
	assert_eq(loader.errors, PackedStringArray())
	for id: String in skills:
		var kind: String = skills[id]["kind"]
		assert_true(SkillEffects.TRIGGERS[kind].any(
				func(trigger: String) -> bool: return not effects.rows(id, trigger).is_empty()), id)
