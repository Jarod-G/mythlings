extends GutTest
## E13-8: the unique relics, bought with Mist Shards, worn in a slot, applied in the fight.

const NOW := 1796083200
const ELEMENTS_COVERED: Array[String] = ["flame", "tide", "sylve", "rock", "storm", "frost"]

var _uniques: UniqueRelics
var _upgrades: Upgrades


func before_all() -> void:
	var loader := DataLoader.new()
	_uniques = UniqueRelics.load_from(loader)
	_upgrades = Upgrades.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())


func _state(shards := 200) -> PlayerState:
	var state := PlayerState.new_game(NOW)
	state.grant_starter_team([{"monster_id": "ember_fox", "row": 0, "col": 0},
			{"monster_id": "granite_ram", "row": 0, "col": 1}], NOW)
	if shards > 0:
		state.add_currency("mist_shards", shards, NOW)
	state.add_currency("gold", 100000, NOW)
	return state


func _relics(state: PlayerState, id := "ember_fox") -> Array:
	return state.get_monster(id)["relics"]


func test_there_is_one_per_triangle_element_and_each_has_its_texts() -> void:
	var elements := _uniques.items().map(func(item: Dictionary) -> String: return item["element"])
	assert_eq(elements, Array(ELEMENTS_COVERED))
	for item: Dictionary in _uniques.items():
		for key: String in ["name", "desc"]:
			var text := "relic.%s.%s" % [item["id"], key]
			assert_ne(tr(text), text)


func test_buying_spends_shards_once() -> void:
	var state := _state(100)
	assert_eq(_uniques.buy(state, "ember_fang", NOW), PackedStringArray())
	assert_eq(state.get_currency("mist_shards"), 40)
	assert_eq(state.get_uniques(), ["ember_fang"])
	var before := state.to_dict()
	for id: String in ["ember_fang", "stone_aegis", "nothing"]:
		assert_gt(_uniques.buy(state, id, NOW).size(), 0, id)
	assert_eq(state.to_dict(), before)


func test_one_unique_per_monster_and_one_wearer_per_unique() -> void:
	var state := _state()
	_uniques.buy(state, "ember_fang", NOW)
	_uniques.buy(state, "stone_aegis", NOW)
	assert_eq(state.equip_unique("ember_fox", 0, "ember_fang", _upgrades, NOW), PackedStringArray())
	assert_gt(state.equip_unique("ember_fox", 1, "stone_aegis", _upgrades, NOW).size(), 0)
	assert_eq(state.equip_unique("ember_fox", 0, "stone_aegis", _upgrades, NOW), PackedStringArray())
	assert_eq(state.equip_unique("granite_ram", 1, "stone_aegis", _upgrades, NOW), PackedStringArray())
	assert_eq(_relics(state), [null, null])
	assert_eq(_relics(state, "granite_ram"), [null, {"unique": "stone_aegis"}])
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())
	assert_gt(state.upgrade_relic("granite_ram", 1, _upgrades, NOW).size(), 0)
	assert_gt(state.reforge_relic("granite_ram", 1, "atk", _upgrades, NOW).size(), 0)
	assert_eq(state.unequip_unique("granite_ram", 1, NOW), PackedStringArray())
	assert_eq(_relics(state, "granite_ram"), [null, null])


func test_a_forged_relic_it_replaces_gives_its_gold_back() -> void:
	var state := _state()
	_uniques.buy(state, "ember_fang", NOW)
	var gold := state.get_currency("gold")
	state.forge_relic("ember_fox", 0, "atk", _upgrades, NOW)
	state.upgrade_relic("ember_fox", 0, _upgrades, NOW)
	state.upgrade_relic("ember_fox", 0, _upgrades, NOW)
	assert_eq(state.equip_unique("ember_fox", 0, "ember_fang", _upgrades, NOW), PackedStringArray())
	assert_eq(state.get_currency("gold"), gold)


func test_bad_saved_uniques_are_refused() -> void:
	var state := _state()
	_uniques.buy(state, "ember_fang", NOW)
	var good := state.to_dict()
	var worn := {"unique": "ember_fang"}
	for change: Callable in [
			func(data: Dictionary) -> void: data["uniques"] = ["ember_fang", "ember_fang"],
			func(data: Dictionary) -> void: data.erase("uniques"),
			func(data: Dictionary) -> void: data["monsters"]["ember_fox"]["relics"] = [worn, worn],
			func(data: Dictionary) -> void:
				data["monsters"]["ember_fox"]["relics"][0] = {"unique": "stone_aegis"}]:
		var data := good.duplicate(true)
		change.call(data)
		assert_gt(PlayerState.validate(data).size(), 0)


func test_a_version_8_save_migrates() -> void:
	var data := _state().to_dict()
	data["version"] = 8
	data.erase("uniques")
	var migrated := PlayerState.migrate(data)
	assert_eq(migrated["uniques"], [])
	assert_eq(PlayerState.validate(migrated), PackedStringArray())


func _fight_input(relics: Array, version := 5) -> Dictionary:
	var player := []
	var ids := ["ember_fox", "granite_ram", "reef_hippocamp", "moss_toad", "lantern_wisp"]
	for i in 5:
		player.append({"monster_id": ids[i], "level": 1, "row": i / 3, "col": i % 3})
	# The second one stands in front of the enemy: it gets hit.
	player[1]["relics"] = relics
	return {"version": version, "mode": "tower", "seed": 7, "teams": {"player": player,
			"enemy": [{"monster_id": "hollow_slime", "source": "enemies", "level": 1, "row": 0, "col": 0}]}}


func _events(relic_id: String, enemy_level := 1) -> Array:
	var engine := CombatEngine.load_from(DataLoader.new())
	var input := _fight_input([{"unique": relic_id}, null])
	input["teams"]["enemy"][0]["level"] = enemy_level
	var combat_log := engine.simulate(input)
	assert_eq(engine.errors, PackedStringArray())
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, engine.time_limit),
			PackedStringArray())
	return combat_log["events"].filter(func(event: Dictionary) -> bool:
		return event.get("cause", event.get("reason")) == "relic")


func test_start_effects_are_logged_with_the_relic_cause() -> void:
	assert_eq(_events("sylvan_bark")[0]["type"], "shield")
	assert_eq(_events("storm_feather")[0]["delta"], 30)
	var heals := _events("ember_fang", 20)
	assert_false(heals.is_empty())
	assert_eq(heals[0]["type"], "heal")


func test_the_input_is_checked() -> void:
	var engine := CombatEngine.load_from(DataLoader.new())
	var worn := {"unique": "ember_fang"}
	for input: Dictionary in [_fight_input([worn, null], 4), _fight_input([worn, worn]),
			_fight_input([{"unique": "nothing"}, null])]:
		assert_eq(engine.simulate(input), {})
	assert_eq(CombatLogValidator.input_version(_fight_input([worn, null])["teams"]["player"], 3), CombatLogValidator.DUO_VERSION)
	assert_eq(CombatLogValidator.input_version(_fight_input([null, null])["teams"]["player"], 3), CombatLogValidator.DUO_VERSION)
