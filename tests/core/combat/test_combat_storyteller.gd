extends GutTest
## E16-6: the Storyteller bonus of C1 version 6 in the fight.

const PLAYER := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]
const ENEMIES := ["tornit_giant", "draugr_warrior", "moss_toad", "fafnir_wyrm", "bennu_phoenix"]

var _engine: CombatEngine


func before_all() -> void:
	_engine = CombatEngine.load_from(DataLoader.new())


func _team(ids: Array) -> Array:
	var team := []
	for i in ids.size():
		team.append({"monster_id": ids[i], "level": 30, "row": floori(i / 3.0), "col": i % 3})
	return team


func _fight(bonus := {}, mode := "tower") -> Dictionary:
	var input := {"version": 3, "mode": mode, "seed": 7,
			"teams": {"player": _team(PLAYER), "enemy": _team(ENEMIES)}}
	CombatLogValidator.add_storyteller(input, bonus)
	return input


func _log(input: Dictionary) -> Dictionary:
	var result: Dictionary = _engine.simulate(input)
	assert_eq(_engine.errors, PackedStringArray())
	assert_eq(CombatLogValidator.new().validate_log(result, input, _engine.time_limit),
			PackedStringArray())
	return result


func _main(stat: String, value: int) -> Dictionary:
	return {"main": {stat: value}, "unique": [], "milestones": []}


func _unique(effect: String, value: int) -> Dictionary:
	return {"main": {}, "unique": [{"effect": effect, "value": value}], "milestones": []}


func _events(result: Dictionary, type: String, key := "") -> Array:
	return result["events"].filter(func(event: Dictionary) -> bool:
		return event["type"] == type and (key == "" or event.has(key)))


func _spawn(result: Dictionary, uid: String) -> Dictionary:
	return _events(result, "spawn").filter(
			func(event: Dictionary) -> bool: return event["actor"]["uid"] == uid)[0]


func test_an_empty_bonus_leaves_the_input_alone() -> void:
	var input := _fight()
	assert_eq(input["version"], 3)
	assert_false(input.has("storyteller"))


func test_a_version_6_fight_without_effects_is_the_old_fight() -> void:
	var zero := _main("atk", 0)
	assert_eq(_fight(zero)["version"], 6)
	assert_true(_log(_fight(zero)) == _log(_fight()))


func test_each_main_stat_changes_the_fight() -> void:
	var plain := _log(_fight())
	for stat: String in ["atk", "hp", "def", "spd", "skill_power"]:
		assert_true(_log(_fight(_main(stat, 200))) != plain, stat)
	var tough := _log(_fight(_main("hp", 100)))
	var hp: int = _spawn(plain, "p0")["max_hp"]
	assert_eq(_spawn(tough, "p0")["max_hp"], (hp * 1100 + 500) / 1000)
	assert_eq(_spawn(tough, "e0")["max_hp"], _spawn(plain, "e0")["max_hp"], "one side only")


func test_each_unique_effect_changes_the_fight() -> void:
	var plain := _log(_fight())
	for effect: String in ["crit_chance", "armor_pierce", "heal_bonus", "start_shield",
			"regeneration", "dodge", "status_resist", "area_reduction", "first_turn_speed",
			"counter_chance", "energy_per_hit", "effect_duration", "main_element_damage"]:
		assert_true(_log(_fight(_unique(effect, 500))) != plain, effect)
	assert_true(_log(_fight(_unique("start_energy", 50))) != plain, "start_energy")


func test_the_effects_mark_their_events() -> void:
	assert_gt(_events(_log(_fight(_unique("crit_chance", 1000))), "damage", "crit").size(), 0)
	assert_gt(_events(_log(_fight(_unique("dodge", 500))), "damage", "dodged").size(), 0)
	assert_gt(_events(_log(_fight(_unique("counter_chance", 1000))), "action", "counter").size(), 0)
	var shielded := _log(_fight(_unique("start_shield", 100)))
	assert_eq(_events(shielded, "shield").filter(
			func(event: Dictionary) -> bool: return event["cause"] == "gear").size(), 5)


func test_boss_damage_only_hits_bosses_harder() -> void:
	var boss := {"monster_id": "cinder_titan", "source": "enemies", "level": 60, "row": 0, "col": 1}
	var plain := _fight({}, "boss")
	plain["teams"]["enemy"] = [boss]
	var hunted := _fight(_unique("boss_damage", 500), "boss")
	hunted["teams"]["enemy"] = [boss]
	assert_gt(_log(hunted)["events"][-1]["score"], _log(plain)["events"][-1]["score"])
	assert_true(_log(_fight(_unique("boss_damage", 500))) == _log(_fight()), "no boss here")


func test_same_seed_same_log_with_rolls() -> void:
	var bonus := _unique("crit_chance", 300)
	assert_true(_log(_fight(bonus)) == _log(_fight(bonus)))


func test_a_bad_bonus_is_refused() -> void:
	for bonus: Dictionary in [_main("luck", 10), _main("atk", -1), _main("atk", 1001),
			_unique("wings", 10), _unique("start_energy", 101)]:
		var input := _fight(bonus)
		assert_eq(_engine.simulate(input), {})
	var old := _fight(_main("atk", 10))
	old["version"] = 5
	assert_eq(_engine.simulate(old), {}, "needs version 6")


func test_campaign_fights_and_team_power_use_the_worn_gear() -> void:
	var campaign := Campaign.load_from(DataLoader.new())
	var data := PlayerState.new_game(0).to_dict()
	for unit: Dictionary in _team(PLAYER):
		data["monsters"][unit["monster_id"]] = {"level": 30, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": 0}
		data["team"].append({"monster_id": unit["monster_id"], "row": unit["row"],
				"col": unit["col"]})
	var state := PlayerState.from_dict(data)
	var power := TeamInsight.load_from(DataLoader.new()).team_power()
	var bare := power.of(state, state.get_team())
	assert_false(campaign.combat_input("dunes_01", state, 1).has("storyteller"))
	state.change_gear("scholar_hat", "mythic", 10, 1, 1)
	state.set_equipped("hat", "scholar_hat:mythic:10", 1)
	var input := campaign.combat_input("dunes_01", state, 1)
	assert_eq(input["version"], CombatLogValidator.DUO_VERSION)
	assert_eq(input["storyteller"], {"player": state.get_storyteller_bonus()})
	assert_gt(power.of(state, state.get_team()), bare)
	assert_eq(power.of(state, state.get_team(), {}), bare)
