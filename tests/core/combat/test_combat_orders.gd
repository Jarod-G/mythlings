extends GutTest
## E1-5: pre-combat orders. The target priority picks among the cells the unit can reach (back-row
## protection, E1-2) and the ultimate timing holds a full gauge until its trigger is true.

const FIXTURES := "res://tests/fixtures/combat/engine/"

const TEAM := [["blade_a", 0, 0], ["guard_b", 0, 1], ["stalker_c", 1, 0], ["support_d", 1, 1], ["arc_e", 0, 2]]
const WALLS := [["wall", 0, 0], ["wall", 0, 1], ["wall", 0, 2], ["wall", 1, 0], ["wall", 1, 1]]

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


func _fight_input(player: Array, enemy: Array, mode := "tower") -> Dictionary:
	return {"version": 1, "mode": mode, "seed": 7, "teams": {"player": player, "enemy": enemy}}


## `p0` is `first`, followed by four walls (they deal 1 damage per hit).
func _team_led_by(first: String, row := 0, col := 0) -> Array:
	var specs := [[first, row, col]]
	for cell: Array in [[0, 0], [0, 1], [0, 2], [1, 0], [1, 1], [1, 2]]:
		if specs.size() < 5 and not (cell[0] == row and cell[1] == col):
			specs.append(["wall", cell[0], cell[1]])
	return _units(specs)


## Uid of the first basic-attack target of `p0` with the given target order.
func _first_target(player: Array, enemy: Array, order := "") -> String:
	if order != "":
		player[0]["orders"] = {"target": order}
	var engine := _engine()
	var combat_log := engine.simulate(_fight_input(player, enemy))
	assert_eq(engine.errors, PackedStringArray(), "engine errors")
	for event: Dictionary in combat_log["events"]:
		if event["type"] == "action" and event["actor"]["uid"] == "p0":
			return event["targets"][0]["uid"]
	return ""


# --- target priority -----------------------------------------------------------------

func test_closest_is_the_default_and_attacks_the_facing_enemy() -> void:
	var enemy := _units([["hollow_b", 0, 0], ["hollow_a", 0, 1]], "enemies")
	assert_eq(_first_target(_team_led_by("blade_a"), enemy), "e0")
	assert_eq(_first_target(_team_led_by("blade_a"), enemy, "closest"), "e0")


func test_weakest_picks_the_lowest_current_hp() -> void:
	# hollow_b 900 HP faces the attacker, hollow_c 600 HP is two columns away.
	var enemy := _units([["hollow_b", 0, 0], ["hollow_a", 0, 1], ["hollow_c", 0, 2]], "enemies")
	assert_eq(_first_target(_team_led_by("blade_a"), enemy, "weakest"), "e2")


func test_weakest_does_not_break_the_back_row_protection() -> void:
	# hollow_c (600 HP) hides behind hollow_b: the weakest reachable enemy is hollow_a.
	var enemy := _units([["hollow_b", 0, 0], ["hollow_c", 1, 0], ["hollow_a", 0, 1]], "enemies")
	assert_eq(_first_target(_team_led_by("blade_a"), enemy, "weakest"), "e2")


func test_weakest_ties_go_to_the_closest() -> void:
	var enemy := _units([["hollow_a", 0, 2], ["hollow_a", 0, 1]], "enemies")
	assert_eq(_first_target(_team_led_by("blade_a"), enemy, "weakest"), "e1")


func test_back_row_picks_an_unprotected_back_enemy() -> void:
	var enemy := _units([["hollow_a", 0, 0], ["hollow_d", 1, 2]], "enemies")
	assert_eq(_first_target(_team_led_by("blade_a"), enemy, "back_row"), "e1")


func test_back_row_falls_back_to_closest_when_protected() -> void:
	var enemy := _units([["hollow_a", 0, 0], ["hollow_d", 1, 0]], "enemies")
	assert_eq(_first_target(_team_led_by("blade_a"), enemy, "back_row"), "e0")


func test_back_row_reaches_a_protected_enemy_for_a_stalker() -> void:
	# Closest back-row enemy for the stalker, not the lowest HP one of its default rule.
	var enemy := _units([["hollow_a", 0, 0], ["hollow_e", 1, 0], ["hollow_c", 1, 2]], "enemies")
	assert_eq(_first_target(_team_led_by("stalker_c"), enemy), "e2")
	assert_eq(_first_target(_team_led_by("stalker_c"), enemy, "back_row"), "e1")


func test_closest_keeps_the_stalker_rule_for_a_stalker() -> void:
	var enemy := _units([["hollow_a", 0, 0], ["hollow_c", 1, 2]], "enemies")
	assert_eq(_first_target(_team_led_by("stalker_c"), enemy, "closest"), "e1")


func test_support_picks_the_reachable_enemy_support() -> void:
	var enemy := _units([["hollow_a", 0, 0], ["hollow_e", 1, 2]], "enemies")
	assert_eq(_first_target(_team_led_by("blade_a"), enemy, "support"), "e1")


func test_support_falls_back_to_closest_when_protected_or_absent() -> void:
	var protected := _units([["hollow_a", 0, 0], ["hollow_e", 1, 0]], "enemies")
	assert_eq(_first_target(_team_led_by("blade_a"), protected, "support"), "e0")
	var absent := _units([["hollow_a", 0, 0], ["hollow_d", 1, 2]], "enemies")
	assert_eq(_first_target(_team_led_by("blade_a"), absent, "support"), "e0")


func test_the_target_order_also_aims_the_ultimate() -> void:
	var player := _team_led_by("twin")
	player[0]["orders"] = {"target": "back_row"}
	var enemy := _units([["wall", 0, 0], ["wall", 1, 2]])
	var casts := _casts(_engine().simulate(_fight_input(player, enemy)), "p0")
	assert_gt(casts.size(), 0)
	assert_eq(casts[0]["targets"][0]["uid"], "e1")


# --- ultimate timing -----------------------------------------------------------------

func _casts(combat_log: Dictionary, uid: String) -> Array:
	return combat_log["events"].filter(
			func(e: Dictionary) -> bool: return e["type"] == "ultimate" and e["actor"]["uid"] == uid)


## HP share of every unit matched by `matches` just before event `index`.
func _lowest_share(events: Array, index: int, matches: Callable) -> float:
	var max_hp := {}
	var hp := {}
	for i in index:
		var event: Dictionary = events[i]
		if event["type"] == "spawn" and matches.call(event):
			max_hp[event["actor"]["uid"]] = float(event["max_hp"])
			hp[event["actor"]["uid"]] = float(event["hp"])
		elif event["type"] == "damage" and hp.has(event["targets"][0]["uid"]):
			hp[event["targets"][0]["uid"]] = float(event["hp"])
	var lowest := 1.0
	for uid: String in hp:
		lowest = minf(lowest, hp[uid] / max_hp[uid])
	return lowest


## A boss the walls and `twin` can bring below 50 % HP before the time limit.
func _boss_fight(order: String, boss_threshold := 0.5) -> Dictionary:
	var player := _team_led_by("twin")
	player[0]["orders"] = {"ultimate": order}
	player[0]["level"] = 50
	var engine := _engine()
	engine.boss_threshold = boss_threshold
	var input := _fight_input(player, _units([["hollow_small_boss", 0, 0]], "enemies"), "boss")
	var combat_log := engine.simulate(input)
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, engine.time_limit),
			PackedStringArray(), "C1 violations")
	return combat_log


func _boss_share_at_first_cast(combat_log: Dictionary) -> float:
	var events: Array = combat_log["events"]
	var index := events.find(_casts(combat_log, "p0")[0])
	return _lowest_share(events, index,
			func(e: Dictionary) -> bool: return e["monster_id"] == "hollow_small_boss")


func test_asap_is_the_default_ultimate_timing() -> void:
	assert_eq(JSON.stringify(_boss_fight("asap")),
			JSON.stringify(_boss_fight_without_orders()))
	assert_gt(_boss_share_at_first_cast(_boss_fight("asap")), 0.5)


func _boss_fight_without_orders() -> Dictionary:
	var player := _team_led_by("twin")
	player[0]["level"] = 50
	return _engine().simulate(_fight_input(player, _units([["hollow_small_boss", 0, 0]], "enemies"), "boss"))


func test_boss_below_50_holds_the_ultimate_until_the_boss_is_under_half_hp() -> void:
	var combat_log := _boss_fight("boss_below_50")
	assert_gt(_casts(combat_log, "p0").size(), 0, "it does fire")
	assert_lt(_boss_share_at_first_cast(combat_log), 0.5)


func test_the_boss_threshold_moves_the_trigger() -> void:
	var combat_log := _boss_fight("boss_below_50", 0.8)
	assert_gt(_casts(combat_log, "p0").size(), 0)
	assert_lt(_boss_share_at_first_cast(combat_log), 0.8)
	assert_gt(_boss_share_at_first_cast(combat_log), 0.5)


func test_boss_trigger_casts_as_soon_as_possible_without_a_boss() -> void:
	var enemy := _units(WALLS)
	var player := _team_led_by("twin")
	var plain: Dictionary = _engine().simulate(_fight_input(player, enemy))
	player[0]["orders"] = {"ultimate": "boss_below_50"}
	var ordered: Dictionary = _engine().simulate(_fight_input(player, enemy))
	assert_gt(_casts(ordered, "p0").size(), 0)
	assert_eq(JSON.stringify(ordered), JSON.stringify(plain))


func test_ally_below_30_holds_the_ultimate_until_an_ally_is_under_30_percent() -> void:
	# The enemy blade wears down support_d (p1), which stands in front of it.
	var player := _units([["twin", 0, 1], ["support_d", 0, 0], ["wall", 0, 2], ["wall", 1, 1], ["wall", 1, 2]])
	player[0]["orders"] = {"ultimate": "ally_below_30"}
	var input := _fight_input(player, _units([["blade_a", 0, 0]]))
	var engine := _engine()
	var combat_log := engine.simulate(input)
	var casts := _casts(combat_log, "p0")
	assert_gt(casts.size(), 0, "it does fire")
	var events: Array = combat_log["events"]
	assert_lt(_lowest_share(events, events.find(casts[0]),
			func(e: Dictionary) -> bool: return e["actor"]["side"] == "player"), 0.3)


func test_a_held_ultimate_keeps_attacking() -> void:
	var player := _team_led_by("twin")
	player[0]["orders"] = {"ultimate": "ally_below_30"}
	var combat_log := _engine().simulate(_fight_input(player, _units(WALLS)))
	assert_eq(_casts(combat_log, "p0").size(), 0, "walls never lose 70 % of their HP")
	var actions: Array = combat_log["events"].filter(
			func(e: Dictionary) -> bool: return e["type"] == "action" and e["actor"]["uid"] == "p0")
	assert_gt(actions.size(), 10)


# --- determinism ---------------------------------------------------------------------

func test_changing_an_order_changes_the_log_and_the_same_orders_give_the_same_log() -> void:
	var enemy := _units([["hollow_b", 0, 0], ["hollow_a", 0, 1], ["hollow_c", 0, 2]], "enemies")
	var input := _fight_input(_units(TEAM), enemy)
	var plain := JSON.stringify(_engine().simulate(input))
	input["teams"]["player"][0]["orders"] = {"target": "weakest"}
	var ordered := JSON.stringify(_engine().simulate(input))
	assert_ne(ordered, plain)
	assert_eq(JSON.stringify(_engine().simulate(input.duplicate(true))), ordered)


func test_the_thresholds_are_read_from_data() -> void:
	assert_eq([_engine().boss_threshold, _engine().ally_threshold], [0.5, 0.3])
	assert_eq(_engine("balance_alt.csv").boss_threshold, 0.8)
