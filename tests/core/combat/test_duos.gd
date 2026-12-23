extends GutTest
## #799: a link whose two monsters have cast launches its duo once (C1 §3.5).

var loader: DataLoader
var links: HiddenLinks
var engine: CombatEngine


func before_all() -> void:
	loader = DataLoader.new()
	links = HiddenLinks.load_from(loader)
	engine = CombatEngine.load_from(loader)


func _unit(id: String, row: int, col: int, level := 30) -> Dictionary:
	return {"monster_id": id, "level": level, "row": row, "col": col}


## The Egyptian pair, side by side or apart, in a long fight.
func _make_input(version := 7, second_col := 1) -> Dictionary:
	var player := [_unit("sun_cobra", 0, 0), _unit("bennu_phoenix", 0, second_col)]
	for spec: Array in [["granite_ram", 1, 2], ["moss_toad", 1, 0], ["tide_sprite", 1, 1]]:
		player.append(_unit(spec[0], spec[1], spec[2]))
	return {"version": version, "mode": "tower", "seed": 4, "teams": {"player": player,
			"enemy": [_unit("stone_troll", 0, 0), _unit("granite_ram", 0, 1),
					_unit("granite_ram", 0, 2)]}}


func _duos(combat_log: Dictionary) -> Array:
	return combat_log["events"].filter(
			func(e: Dictionary) -> bool: return e["type"] == "duo")


func test_every_link_has_its_duo() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var effects := links.duo_effects(loader, loader.load_table("duo_effects"))
	for id in links.ids():
		assert_false(effects.rows(id, "cast").is_empty(), id)


func test_the_duo_fires_once_after_both_ultimates() -> void:
	var input := _make_input()
	var combat_log := engine.simulate(input)
	var duos := _duos(combat_log)
	assert_eq(duos.size(), 1)
	assert_eq([duos[0]["link_id"], duos[0]["actor"]["uid"], duos[0]["partner"]["uid"]],
			["solar_court", "p0", "p1"])
	var cast := {}
	for event: Dictionary in combat_log["events"]:
		if event["type"] == "duo":
			break
		if event["type"] == "ultimate":
			cast[event["actor"]["uid"]] = true
	assert_true(cast.has("p0") and cast.has("p1"))
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, engine.time_limit),
			PackedStringArray())
	assert_eq(engine.simulate(input), combat_log, "deterministic")


func test_the_effects_carry_the_duo_cause() -> void:
	var input := _make_input()
	input["teams"]["player"][0]["monster_id"] = "reef_hippocamp"
	input["teams"]["player"][1]["monster_id"] = "abyss_scylla"
	var events: Array = engine.simulate(input)["events"]
	assert_eq(_duos({"events": events})[0]["link_id"], "sea_chariot")
	assert_true(events.any(func(e: Dictionary) -> bool:
		return e["type"] == "damage" and e["cause"] == "duo"))


func test_no_duo_when_apart_or_in_an_older_input() -> void:
	assert_eq(_duos(engine.simulate(_make_input(7, 2))), [])
	assert_eq(_duos(engine.simulate(_make_input(6))), [])


func test_new_game_inputs_turn_duos_on() -> void:
	assert_eq(CombatLogValidator.input_version([], 3), 7)
	var input := {"version": 7}
	CombatLogValidator.add_storyteller(input, {"attack": 1})
	assert_eq(input["version"], 7)


func test_a_duo_of_the_player_is_recorded_once() -> void:
	var state := PlayerState.new_game(1000)
	var seen := HiddenLinks.seen_in(engine.simulate(_make_input()))
	assert_eq(seen, ["solar_court"])
	assert_eq(state.record_duos(seen, 1001), ["solar_court"])
	assert_eq(state.record_duos(seen, 1002), [])
	assert_eq(state.get_duos_seen(), ["solar_court"])
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())
