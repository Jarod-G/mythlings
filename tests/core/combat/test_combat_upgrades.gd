extends GutTest
## E4-4 / contract C1 version 2: awakening and relics of the player's monsters apply in fights.

const NOW := 1796083200
const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["storm_hare", 0, 2],
		["lantern_wisp", 1, 0], ["tide_sprite", 1, 1]]
const RELICS := [{"stat": "hp", "plus": 10}, {"stat": "atk", "plus": 0}]

var loader: DataLoader
var engine: CombatEngine


func before_each() -> void:
	loader = DataLoader.new()
	engine = CombatEngine.load_from(loader)


func _fight_input(version: int, first := {}) -> Dictionary:
	var player := []
	for spec: Array in TEAM:
		player.append({"monster_id": spec[0], "level": 11, "row": spec[1], "col": spec[2]})
	player[0].merge(first, true)
	var enemy := [{"monster_id": "hollow_slime", "source": "enemies", "level": 1, "row": 0, "col": 0}]
	return {"version": version, "mode": "tower", "seed": 3,
			"teams": {"player": player, "enemy": enemy}}


func _simulate(input: Dictionary) -> Dictionary:
	var combat_log := engine.simulate(input)
	assert_eq(engine.errors, PackedStringArray())
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, engine.time_limit),
			PackedStringArray())
	return combat_log


func _assert_refused(input: Dictionary, about: String) -> void:
	assert_eq(engine.simulate(input), {}, about)
	assert_true(Array(engine.errors).any(func(e: String) -> bool: return e.contains(about)),
			"%s: %s" % [about, engine.errors])


func test_stars_and_relics_boost_the_spawned_unit() -> void:
	var upgrades := Upgrades.load_from(loader)
	var base := MonsterCatalog.load_from(loader).get_def("ember_fox")
	var expected := upgrades.combat_definition(base,
			{"level": 11, "stars": 3, "relics": RELICS}, engine.stat_growth)
	var spawn: Dictionary = _simulate(_fight_input(2, {"stars": 3, "relics": RELICS}))["events"][0]
	var plain: Dictionary = _simulate(_fight_input(2))["events"][0]
	assert_eq([spawn["hp"], spawn["max_hp"]], [expected.hp, expected.hp])
	assert_gt(spawn["hp"], plain["hp"])


func test_a_boosted_attack_deals_more_damage() -> void:
	var first_hit := func(combat_log: Dictionary) -> int:
		for event: Dictionary in combat_log["events"]:
			if event["type"] == "damage" and event["actor"]["uid"] == "p0":
				return event["amount"]
		return -1
	var boosted: int = first_hit.call(_simulate(_fight_input(2, {"stars": 5, "relics": RELICS})))
	assert_gt(boosted, first_hit.call(_simulate(_fight_input(2))))


func test_the_values_of_an_owned_monster_go_straight_into_the_input() -> void:
	var state := PlayerState.new_game(NOW)
	state.roll_capture(MonsterCatalog.load_from(loader).get_def("ember_fox"),
			CaptureRules.load_from(loader), false, _lucky_rng(), NOW)
	var upgrades := Upgrades.load_from(loader)
	state.add_currency("gold", upgrades.forge_gold(), NOW)
	assert_eq(state.forge_relic("ember_fox", 1, "def", upgrades, NOW), PackedStringArray())
	var owned := state.get_monster("ember_fox")
	var input := _fight_input(2, {"stars": owned["stars"], "relics": owned["relics"]})
	# Through JSON, as a saved or submitted team would be: numbers come back as floats.
	_simulate(JSON.parse_string(JSON.stringify(input)))


## An Rng whose first roll captures a common monster.
func _lucky_rng() -> Rng:
	var seed := 0
	while not Rng.new(seed).chance(CaptureRules.load_from(loader).chance("common")):
		seed += 1
	return Rng.new(seed)


func test_version_1_and_a_bare_version_2_give_the_same_log() -> void:
	var one := _simulate(_fight_input(1))
	assert_eq(JSON.stringify(_simulate(_fight_input(2))), JSON.stringify(one))
	assert_eq(one["version"], 1, "the log version does not change")
	var defaults := _fight_input(2, {"stars": 0, "relics": [null, null]})
	assert_eq(JSON.stringify(_simulate(defaults)), JSON.stringify(one))


func test_version_1_never_carries_stars_or_relics() -> void:
	_assert_refused(_fight_input(1, {"stars": 1}), "stars")
	_assert_refused(_fight_input(1, {"relics": [null, null]}), "relics")


func test_enemies_cannot_be_upgraded() -> void:
	var input := _fight_input(2)
	input["teams"]["enemy"][0]["stars"] = 1
	_assert_refused(input, "stars")


func test_bad_values_are_refused() -> void:
	_assert_refused(_fight_input(99), "version")
	for stars: Variant in [-1, 6, 1.5, "2"]:
		_assert_refused(_fight_input(2, {"stars": stars}), "stars")
	for relics: Variant in [[], [null], [null, null, null], "hp", [{"stat": "luck", "plus": 0}, null],
			[{"stat": "hp"}, null], [{"stat": "hp", "plus": 11}, null],
			[{"stat": "hp", "plus": -1}, null], [null, "atk"]]:
		_assert_refused(_fight_input(2, {"relics": relics}), "relic")


func test_an_engine_without_upgrade_data_refuses_upgrades() -> void:
	var tables := {}
	for table: String in ["monsters", "skills", "skill_effects", "enemies", "lineages", "balance"]:
		tables[table] = loader.load_table(table)
	engine = CombatEngine.new(loader, tables)
	_assert_refused(_fight_input(2, {"stars": 1}), "awakening")
	_simulate(_fight_input(2))
