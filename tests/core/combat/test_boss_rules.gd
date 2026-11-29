extends GutTest
## E6-7b: Titan phases at 66 % and 33 % HP and the Mist affix of the week (C1 version 4).

const NOW := 1796083200
const TEAM := [["sun_cobra", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
		["moss_toad", 1, 0], ["tide_sprite", 1, 1]]

var loader: DataLoader
var engine: CombatEngine
var rules: BossRules


func before_all() -> void:
	loader = DataLoader.new()
	engine = CombatEngine.load_from(loader)
	rules = BossRules.load_from(loader)


func _fight_input(affix := "", team_level := 20, boss := "cinder_titan", version := 4,
		boss_level := 25) -> Dictionary:
	var player := TEAM.map(func(unit: Array) -> Dictionary:
		return {"monster_id": unit[0], "level": team_level, "row": unit[1], "col": unit[2]})
	var input := {"version": version, "mode": "boss", "seed": 5, "teams": {"player": player,
			"enemy": [{"monster_id": boss, "source": "enemies", "level": boss_level, "row": 0,
					"col": 1}]}}
	if affix != "":
		input["affix"] = affix
	return input


func _run(input: Dictionary) -> Array:
	var combat_log := engine.simulate(input)
	assert_eq(engine.errors, PackedStringArray())
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, engine.time_limit),
			PackedStringArray())
	return combat_log.get("events", [])


func _of(events: Array, type: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool: return e["type"] == type)


## Events of `type` whose actor (or target, with `on_target`) is on `side`.
func _by(events: Array, type: String, side: String, on_target := false) -> Array:
	return _of(events, type).filter(func(e: Dictionary) -> bool:
		var ref: Variant = e["targets"][0] if on_target else e["actor"]
		return ref != null and ref["side"] == side)


func _total(events: Array, key: String) -> int:
	return events.reduce(func(sum: int, e: Dictionary) -> int: return sum + int(e[key]), 0)


func test_the_data_has_eight_small_affixes_and_two_phases() -> void:
	assert_eq(loader.errors, PackedStringArray())
	assert_gte(rules.affix_ids().size(), 8)
	var rows := DataLoader.new().load_table("affixes")
	for id in rules.affix_ids():
		if rows[id]["effect"] != BossRules.STUN_IMMUNE:
			assert_between(rows[id]["value"], 0.01, 0.3, id)
	assert_eq(rules.phases().map(func(p: Dictionary) -> Array: return [p["phase"], p["threshold"]]),
			[[2, 0.66], [3, 0.33]])


func test_a_titan_changes_phase_at_66_and_33_percent() -> void:
	var events := _run(_fight_input("", 60, "cinder_titan", 4, 1))
	var phases := _of(events, "phase")
	assert_eq(phases.map(func(e: Dictionary) -> int: return e["phase"]), [2, 3])
	var hp := 0
	var max_hp := 0
	var thresholds := {2: 0.66, 3: 0.33}
	for event: Dictionary in events:
		if event["type"] == "spawn" and event["actor"]["side"] == "enemy":
			max_hp = event["max_hp"]
			hp = max_hp
		elif event["type"] in ["damage", "heal"] and event["targets"][0]["side"] == "enemy":
			hp = event["hp"]
		elif event["type"] == "phase":
			assert_lte(float(hp) / max_hp, thresholds[int(event["phase"])])


func test_only_version_4_titans_have_phases() -> void:
	assert_eq(_of(_run(_fight_input("", 60, "cinder_titan", 3, 1)), "phase"), [])
	assert_eq(_of(_run(_fight_input("", 60, "echo_flame", 4, 1)), "phase"), [])


func test_boss_stat_affixes() -> void:
	var plain := _run(_fight_input())
	var stronger := _run(_fight_input("cruel_mist"))
	assert_gt(_by(stronger, "damage", "enemy")[0]["amount"],
			_by(plain, "damage", "enemy")[0]["amount"])
	var harder := _run(_fight_input("thick_mist"))
	assert_lt(_by(harder, "damage", "player")[0]["amount"],
			_by(plain, "damage", "player")[0]["amount"])
	var faster := _run(_fight_input("swift_mist"))
	assert_lt(_by(faster, "action", "enemy")[0]["t"], _by(plain, "action", "enemy")[0]["t"])


func test_shield_and_regeneration_affixes() -> void:
	var veiled := _run(_fight_input("veiled_mist"))
	var shields := _of(veiled, "shield").filter(
			func(e: Dictionary) -> bool: return e["cause"] == "affix")
	assert_eq([shields.size(), shields[0]["t"]], [1, 0.0])
	var healing := _of(_run(_fight_input("living_mist")), "heal").filter(
			func(e: Dictionary) -> bool: return e["cause"] == "affix")
	assert_gt(healing.size(), 0)


func test_player_affixes_cut_heals_and_energy() -> void:
	var plain := _run(_fight_input())
	var hurt := _run(_fight_input("", 20, "cinder_titan", 4, 60))
	var withered := _run(_fight_input("withering_mist", 20, "cinder_titan", 4, 60))
	var biggest := func(events: Array) -> int:
		return _by(events, "heal", "player", true).reduce(
				func(best: int, e: Dictionary) -> int: return maxi(best, e["amount"]), 0)
	assert_gt(biggest.call(hurt), 0)
	assert_lt(biggest.call(withered), biggest.call(hurt))
	var numb := _run(_fight_input("numbing_mist"))
	var first_gain := func(events: Array) -> int:
		return _by(events, "energy", "player", true).filter(
				func(e: Dictionary) -> bool: return e["delta"] > 0)[0]["delta"]
	assert_lt(first_gain.call(numb), first_gain.call(plain))


func test_the_unshaken_boss_is_never_stunned() -> void:
	var stuns := func(events: Array) -> int:
		return _by(events, "status", "enemy", true).filter(
				func(e: Dictionary) -> bool: return e["status"] == "stun").size()
	assert_gt(stuns.call(_run(_fight_input())), 0)
	assert_eq(stuns.call(_run(_fight_input("unshaken_mist"))), 0)


func test_an_unknown_affix_is_refused() -> void:
	assert_eq(engine.simulate(_fight_input("no_mist")), {})
	assert_gt(engine.errors.size(), 0)


func test_each_week_has_an_affix_and_48_weeks_give_48_pairs() -> void:
	var titan := Titan.load_from(loader)
	var start := int(Time.get_unix_time_from_datetime_string("2026-11-30"))
	var pairs := {}
	for i in 48:
		var week := titan.of_day(Time.get_date_string_from_unix_time(start + i * 7 * 86400))
		assert_has(rules.affix_ids(), week["affix"])
		pairs["%s %s" % [week["boss_id"], week["affix"]]] = true
	assert_eq(pairs.size(), 48)


func test_every_affix_has_its_french_text() -> void:
	var text := FileAccess.get_file_as_string("res://data/i18n/strings.csv")
	for id in rules.affix_ids():
		assert_string_contains(text, "\naffix.%s.name," % id)
		assert_string_contains(text, "\naffix.%s.description," % id)
