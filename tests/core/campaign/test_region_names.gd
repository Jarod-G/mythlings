extends GutTest
## #808: a region is open once its first level is; a closed one keeps its name secret.


func test_a_region_opens_with_its_first_level() -> void:
	var campaign := Campaign.load_from(DataLoader.new())
	var data := PlayerState.new_game(0).to_dict()
	assert_true(campaign.is_region_open("amber_dunes", PlayerState.from_dict(data)))
	assert_false(campaign.is_region_open("deep_archipelago", PlayerState.from_dict(data)))
	for id: String in campaign.region_level_ids("amber_dunes"):
		data["campaign"]["stars"][id] = 1
	assert_true(campaign.is_region_open("deep_archipelago", PlayerState.from_dict(data)))


func test_a_closed_region_has_no_name() -> void:
	assert_eq(Campaign.region_key("granite_forges", false, true), Campaign.HIDDEN_REGION_KEY)
	assert_eq(Campaign.region_key("granite_forges", true), "region.granite_forges.name")
	assert_eq(Campaign.region_key("granite_forges", true, true), "region.granite_forges.short")
