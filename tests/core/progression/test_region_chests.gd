extends GutTest
## #806: the star chests of a region.

const NOW := 1796083200

var _chests: RegionChests
var _state: PlayerState


func before_each() -> void:
	var loader := DataLoader.new()
	_chests = RegionChests.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())
	_state = PlayerState.new_game(NOW)


func _win(levels: int, stars := 3) -> void:
	var ids := Campaign.load_from(DataLoader.new()).region_level_ids("amber_dunes")
	var data := _state.to_dict()
	for i in levels:
		data["campaign"]["stars"][ids[i]] = stars
	_state = PlayerState.from_dict(data)


func test_each_region_has_three_chests() -> void:
	for region in Campaign.load_from(DataLoader.new()).regions():
		assert_eq(_chests.thresholds(region), [20, 40, 60], region)


func test_stars_already_won_make_a_chest_ready_and_it_pays_once() -> void:
	assert_false(_chests.has_ready(_state))
	_win(14)
	assert_eq(_chests.stars_of(_state, "amber_dunes"), 42)
	assert_true(_chests.is_ready(_state, "amber_dunes", 40))
	assert_false(_chests.is_ready(_state, "amber_dunes", 60))
	assert_eq(_chests.open(_state, "amber_dunes", 40, NOW)["scales"], 30)
	assert_eq(_state.get_currency("scales"), 30)
	assert_eq(_state.get_currency("awakening_shards"), 3)
	assert_eq(_chests.open(_state, "amber_dunes", 40, NOW), {})
	assert_eq(_state.get_currency("scales"), 30)
	assert_true(_chests.has_ready(_state), "the 20 one still waits")


func test_the_opened_chests_are_saved_and_old_saves_load() -> void:
	_win(20)
	_chests.open(_state, "amber_dunes", 60, NOW)
	assert_eq(_state.get_currency("cloth"), 10)
	var loaded := PlayerState.from_dict(_state.to_dict())
	assert_true(RegionChests.is_opened(loaded, "amber_dunes", 60))
	var old := _state.to_dict()
	old.erase("region_chests")
	old["version"] = 16
	var migrated := PlayerState.from_dict(PlayerState.migrate(old))
	assert_not_null(migrated)
	assert_eq(migrated.get_region_chests(), {})
