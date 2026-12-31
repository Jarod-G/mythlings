extends GutTest
## E4-7 / contract C1 version 3: the chosen talents of the player's monsters apply in fights.
## `p0` is ember_fox, a blade; every other talent id below belongs to the blade options.

const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["storm_hare", 0, 2],
		["lantern_wisp", 1, 0], ["tide_sprite", 1, 1]]

var loader: DataLoader
var engine: CombatEngine
var talents: Talents
var fox: MonsterDef


func before_each() -> void:
	loader = DataLoader.new()
	engine = CombatEngine.load_from(loader)
	talents = Talents.load_from(loader)
	fox = MonsterCatalog.load_from(loader).get_def("ember_fox")


func _fight_input(version: int, first := {}, monsters: Array = TEAM) -> Dictionary:
	var player := []
	for spec: Array in monsters:
		player.append({"monster_id": spec[0], "level": 1, "row": spec[1], "col": spec[2]})
	player[0].merge(first, true)
	var enemy := []
	for col in 3:
		enemy.append({"monster_id": "granite_ram", "level": 1, "row": 0, "col": col})
	return {"version": version, "mode": "tower", "seed": 5,
			"teams": {"player": player, "enemy": enemy}}


func _events(input: Dictionary) -> Array:
	var combat_log := engine.simulate(input)
	assert_eq(engine.errors, PackedStringArray())
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, engine.time_limit),
			PackedStringArray())
	return combat_log.get("events", [])


func _with(chosen: Array) -> Array:
	return _events(_fight_input(3, {"talents": chosen}))


## The events of `type` targeting `p0` with this cause or energy reason.
func _on_p0(events: Array, type: String, why: String) -> Array:
	return events.filter(func(e: Dictionary) -> bool:
		return e["type"] == type and e["targets"][0]["uid"] == "p0" \
				and e.get("cause", e.get("reason")) == why)


func _assert_refused(input: Dictionary, about: String) -> void:
	assert_eq(engine.simulate(input), {}, about)
	assert_true(Array(engine.errors).any(func(e: String) -> bool: return e.contains(about)),
			"%s: %s" % [about, engine.errors])


# --- stats ---------------------------------------------------------------------------

func test_a_stat_talent_shows_in_the_spawn_and_in_the_damage() -> void:
	var tough: Dictionary = _with(["blade_t1_hp", null, null])[0]
	assert_eq(tough["max_hp"], roundi(fox.hp * 1.08))
	var first_hit := func(events: Array) -> int:
		for event: Dictionary in events:
			if event["type"] == "damage" and event["actor"]["uid"] == "p0":
				return event["amount"]
		return -1
	assert_gt(first_hit.call(_with(["blade_t1_atk", null, "blade_t3_atk"])),
			first_hit.call(_with([null, null, null])))


func test_talents_apply_on_top_of_stars_and_relics() -> void:
	var upgrades := Upgrades.load_from(loader)
	var relics := [{"stat": "hp", "plus": 4}, null]
	var upgraded := upgrades.combat_definition(fox, {"level": 1, "stars": 2, "relics": relics},
			engine.stat_growth)
	var spawn: Dictionary = _events(_fight_input(3,
			{"stars": 2, "relics": relics, "talents": ["blade_t1_hp", null, null]}))[0]
	assert_eq(spawn["hp"], roundi(upgraded.hp * 1.08))


# --- unit bonuses ------------------------------------------------------------------------

func test_start_energy_and_shield_are_passive_events_at_t_0() -> void:
	var energy := _on_p0(_with([null, "blade_t2_start_energy", null]), "energy", "passive")
	assert_eq(energy.map(func(e: Dictionary) -> Array: return [e["t"], e["delta"]]), [[0.0, 15]])
	var input := _fight_input(3, {"talents": ["guardian_t1_start_shield", null, null]},
			[["granite_ram", 0, 0], ["ember_fox", 0, 1], ["storm_hare", 0, 2],
			["lantern_wisp", 1, 0], ["tide_sprite", 1, 1]])
	var shields := _on_p0(_events(input), "shield", "passive").filter(
			func(e: Dictionary) -> bool: return e["t"] == 0.0)
	var ram_hp: int = MonsterCatalog.load_from(loader).get_def("granite_ram").hp
	assert_eq(shields.map(func(e: Dictionary) -> int: return e["amount"]), [roundi(ram_hp * 0.10)])


func test_lineage_and_talent_bonuses_stay_separate_and_add_up() -> void:
	# Two dracs: +30 lineage energy for p0 (a binder), plus its talent energy.
	var team := [["sun_cobra", 0, 0], ["lerna_hydra", 0, 1], ["storm_hare", 0, 2],
			["lantern_wisp", 1, 0], ["tide_sprite", 1, 1]]
	var events := _events(_fight_input(3, {"talents": [null, "binder_t2_hp", "binder_t3_start_energy"]}, team))
	var start := events.filter(func(e: Dictionary) -> bool:
		return e["type"] == "energy" and e["t"] == 0.0 and e["targets"][0]["uid"] == "p0")
	assert_eq(start.map(func(e: Dictionary) -> Array: return [e["reason"], e["delta"]]),
			[["lineage", 30], ["passive", 30]])


func test_a_lifesteal_talent_heals_with_cause_passive() -> void:
	# No taunter in the team and three foxes opposite: p0 gets hurt.
	var input := _fight_input(3, {"talents": [null, "blade_t2_lifesteal", null]},
			[["ember_fox", 0, 0], ["moss_toad", 0, 1], ["storm_hare", 0, 2],
			["lantern_wisp", 1, 0], ["tide_sprite", 1, 1]])
	for unit: Dictionary in input["teams"]["enemy"]:
		unit["monster_id"] = "ember_fox"
	var events := _events(input)
	var heals := _on_p0(events, "heal", "passive").filter(
			func(e: Dictionary) -> bool: return e["actor"]["uid"] == "p0")
	assert_gt(heals.size(), 0)


func test_a_cancel_talent_cancels_the_first_hit_only() -> void:
	var hits := _with([null, null, "blade_t3_cancel_first_hit"]).filter(
			func(e: Dictionary) -> bool: return e["type"] == "damage" and e["targets"][0]["uid"] == "p0")
	assert_eq(hits[0]["amount"], 0)
	assert_gt(hits[1]["amount"], 0)


func test_a_discount_talent_makes_the_first_ultimate_cheaper() -> void:
	var costs := _with([null, "blade_t2_first_ultimate_discount", null]).filter(
			func(e: Dictionary) -> bool:
				return e["type"] == "energy" and e["reason"] == "ultimate_cast" \
						and e["targets"][0]["uid"] == "p0")
	assert_gt(costs.size(), 0)
	assert_eq(costs[0]["delta"], -85)


# --- versions and refusals ---------------------------------------------------------------

func test_a_bare_version_3_gives_the_version_1_log() -> void:
	var one := JSON.stringify(_events(_fight_input(1)))
	assert_eq(JSON.stringify(_events(_fight_input(3))), one)
	assert_eq(JSON.stringify(_with([null, null, null])), one)


func test_a_team_through_json_is_accepted() -> void:
	var input := _fight_input(3, {"talents": ["blade_t1_atk", null, null]})
	_events(JSON.parse_string(JSON.stringify(input)))


func test_lower_versions_never_carry_talents() -> void:
	for version: int in [1, 2]:
		_assert_refused(_fight_input(version, {"talents": [null, null, null]}), "talents")
	_assert_refused(_fight_input(99), "version")


func test_enemies_have_no_talents() -> void:
	var input := _fight_input(3)
	input["teams"]["enemy"][0] = {"monster_id": "hollow_slime", "source": "enemies", "level": 1,
			"row": 0, "col": 0, "talents": [null, null, null]}
	_assert_refused(input, "talents")


func test_wrong_talents_are_refused() -> void:
	for chosen: Variant in [[], [null, null], "blade_t1_atk", [1, null, null],
			["support_t1_hp", null, null], ["blade_t2_lifesteal", null, null],
			["nope", null, null]]:
		_assert_refused(_fight_input(3, {"talents": chosen}), "talent")


func test_an_engine_without_talent_data_refuses_talents() -> void:
	var tables := {}
	for table: String in ["monsters", "skills", "skill_effects", "enemies", "lineages", "balance"]:
		tables[table] = loader.load_table(table)
	engine = CombatEngine.new(loader, tables)
	_assert_refused(_fight_input(3, {"talents": ["blade_t1_atk", null, null]}), "talent")
	_events(_fight_input(3, {"talents": [null, null, null]}))
