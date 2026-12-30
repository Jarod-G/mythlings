extends GutTest
## #1015: outfits of the Conteur (C3 v26), bought once, worn for free, looks only.

const NOW := 1796083200
const V24 := "res://tests/fixtures/player/c3_v24_state.json"

var _outfits: Outfits


func before_all() -> void:
	_outfits = Outfits.load_from(DataLoader.new())


func _state(gold := 0) -> PlayerState:
	var state := PlayerState.new_game(NOW)
	if gold > 0:
		state.add_currency("gold", gold, NOW)
	return state


func test_eight_outfits_from_cheap_to_dear() -> void:
	var ids := _outfits.ids()
	assert_eq(ids.size(), 8)
	assert_eq(ids[0], PlayerState.BASE_OUTFIT)
	var last := -1
	for id in ids:
		var cost: int = _outfits.price(id)["gold"]
		assert_gt(cost, last, id)
		last = cost
		for field: String in ["name", "story"]:
			var key := "outfit.%s.%s" % [id, field]
			assert_ne(tr(key), key, key)


func test_a_new_game_wears_the_night() -> void:
	var state := _state()
	assert_eq(state.get_outfits(), ["night"])
	assert_eq(_outfits.worn(state), "night")


func test_buying_pays_once() -> void:
	var cost: int = _outfits.price("skald")["gold"]
	var state := _state(cost + 10)
	watch_signals(state)
	assert_eq(_outfits.buy(state, "skald", NOW), PackedStringArray())
	assert_signal_emit_count(state, "changed", 1)
	assert_eq(state.get_currency("gold"), 10)
	assert_eq(state.get_outfits(), ["night", "skald"])
	assert_eq(_outfits.worn(state), "night", "buying does not wear")
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_not_enough_gold() -> void:
	var state := _state(_outfits.price("skald")["gold"] - 1)
	var before := state.to_dict()
	assert_eq(_outfits.buy(state, "skald", NOW).size(), 1)
	assert_eq(state.to_dict(), before)


func test_already_owned_or_unknown() -> void:
	var state := _state(1000000)
	_outfits.buy(state, "skald", NOW)
	var before := state.to_dict()
	for id: String in ["skald", "night", "nothing"]:
		assert_eq(_outfits.buy(state, id, NOW).size(), 1, id)
	assert_eq(state.to_dict(), before)


func test_wearing_is_free_and_needs_the_outfit() -> void:
	var state := _state(_outfits.price("skald")["gold"])
	assert_eq(_outfits.wear(state, "skald", NOW).size(), 1, "not owned")
	assert_eq(_outfits.worn(state), "night")
	_outfits.buy(state, "skald", NOW)
	assert_eq(_outfits.wear(state, "skald", NOW), PackedStringArray())
	assert_eq(_outfits.worn(state), "skald")
	assert_eq(_outfits.wear(state, "night", NOW), PackedStringArray())
	assert_eq(_outfits.worn(state), "night")


func test_an_unknown_worn_outfit_reads_as_the_night() -> void:
	var data := _state().to_dict()
	data["outfits"] = {"owned": ["night", "from_the_future"], "worn": "from_the_future"}
	var state := PlayerState.from_dict(data)
	assert_eq(_outfits.worn(state), "night")
	data["outfits"] = {"owned": ["night"], "worn": "skald"}
	assert_eq(PlayerState.from_dict(data).get_outfit(), "night", "not owned")


func test_bad_sections_are_refused() -> void:
	for bad: Variant in [{"owned": ["night", "night"], "worn": "night"},
			{"owned": "night", "worn": "night"}, {"owned": ["night"]}]:
		var data := _state().to_dict()
		data["outfits"] = bad
		assert_null(PlayerState.from_dict(data), str(bad))


func test_an_old_save_opens_with_the_night() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(V24))
	var state := PlayerState.from_dict(data)
	assert_not_null(state)
	assert_eq(state.get_outfits(), ["night"])
	assert_eq(state.get_outfit(), "night")
	assert_eq(state.get_dailies()["duo_paid"], "")


func test_the_outfit_changes_no_fight() -> void:
	var campaign := Campaign.load_from(DataLoader.new())
	var data := _state().to_dict()
	var ids := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]
	for i in ids.size():
		data["monsters"][ids[i]] = {"level": 5, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": ids[i], "row": floori(i / 3.0), "col": i % 3})
	var plain := PlayerState.from_dict(data)
	data["outfits"] = {"owned": ["night", "sea_wanderer"], "worn": "sea_wanderer"}
	var dressed := PlayerState.from_dict(data)
	var level: String = campaign.level_ids()[0]
	var first := campaign.fight(plain, level, Rng.new(7), NOW)
	assert_eq(first["errors"], PackedStringArray())
	assert_eq(campaign.fight(dressed, level, Rng.new(7), NOW), first)
	assert_eq(dressed.get_storyteller_bonus(), plain.get_storyteller_bonus())
