extends GutTest
## E10-5: what the Grimoire knows: states, completion, matchups, capture places, found links.

const NOW := 1796083200

var _grimoire: Grimoire
var _catalog: MonsterCatalog


func before_all() -> void:
	var loader := DataLoader.new()
	_grimoire = Grimoire.load_from(loader)
	_catalog = MonsterCatalog.load_from(loader)


func _state(owned: Array, threads := {}) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for id: String in owned:
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	data["thread_of_fate"] = threads
	return PlayerState.from_dict(data)


func test_a_monster_is_owned_seen_or_unknown() -> void:
	var state := _state(["ember_fox"], {"tide_sprite": 1, "granite_ram": 0})
	assert_eq(Grimoire.status(state, "ember_fox"), Grimoire.OWNED)
	assert_eq(Grimoire.status(state, "tide_sprite"), Grimoire.SEEN)
	assert_eq(Grimoire.status(state, "granite_ram"), Grimoire.UNKNOWN)


func test_matchups_follow_the_type_chart() -> void:
	assert_eq(Grimoire.strong_against("flame"), PackedStringArray(["sylve"]))
	assert_eq(Grimoire.weak_against("flame"), PackedStringArray(["tide"]))
	assert_eq(Grimoire.weak_against("light"), PackedStringArray(["mist"]))


func test_completion_per_element_and_region() -> void:
	var state := _state(["ember_fox"])
	var flames := Array(_catalog.ids()).filter(
			func(id: String) -> bool: return _catalog.get_def(id).element == "flame")
	assert_eq(_grimoire.element_completion(state, "flame"), floori(100.0 / flames.size()))
	assert_eq(_grimoire.element_completion(state, "tide"), 0)
	assert_eq(_grimoire.regions(), PackedStringArray(["amber_dunes", "deep_archipelago", "forest_lanterns", "granite_forges"]))
	assert_gt(_grimoire.region_completion(state, "amber_dunes"), 0)
	assert_eq(_grimoire.region_completion(state, "deep_archipelago"), 0)
	assert_eq(_grimoire.region_completion(_state(Array(_catalog.ids())), "amber_dunes"), 100)


func test_every_collectible_monster_says_where_it_is_found() -> void:
	var campaign := Campaign.load_from(DataLoader.new())
	var well := Well.load_from(DataLoader.new())
	for id in _catalog.ids():
		var sources := _grimoire.sources(id)
		for region: String in sources["campaign"]:
			assert_gt(sources["campaign"][region].size(), 0, id)
		for number: int in sources["well"]:
			assert_eq(well.get_floor(number)["capture"], id)
	var first := campaign.level(campaign.level_ids()[0])
	assert_has(_grimoire.sources(first["captures"][0])["campaign"]["amber_dunes"], 1)


func test_a_link_is_found_by_owning_both_monsters() -> void:
	assert_eq(_grimoire.found_links(_state(["sun_cobra"]), "sun_cobra").size(), 0)
	var state := _state(["sun_cobra", "bennu_phoenix"])
	assert_eq(_grimoire.found_links(state, "sun_cobra"),
			[{"id": "solar_court", "partner": "bennu_phoenix"}] as Array[Dictionary])
	assert_eq(_grimoire.found_links(state, "bennu_phoenix")[0]["partner"], "sun_cobra")


func test_the_first_source_is_the_earliest_campaign_level_then_the_well() -> void:
	var info := Grimoire.load_from(DataLoader.new())
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	for id in catalog.ids():
		var all := info.sources(id)
		var first := info.first_source(id)
		if not all["campaign"].is_empty():
			var region: String = all["campaign"].keys()[0]
			assert_eq(first, {"region": region, "number": all["campaign"][region][0]}, id)
		elif not all["well"].is_empty():
			assert_eq(first, {"region": "", "number": all["well"][0]}, id)
		else:
			assert_eq(first, {}, id)
