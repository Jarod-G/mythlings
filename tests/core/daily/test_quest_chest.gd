extends GutTest
## #779: the chest of the day, once all its quests are claimed (contract C3 version 16).

const V15_PATH := "res://tests/fixtures/player/c3_v15_state.json"
const NOW := 1796083200
const PAID := {"scales": 20, "awakening_shards": 2, "cloth": 2}

var _dailies: Dailies


func before_all() -> void:
	var loader := DataLoader.new()
	_dailies = Dailies.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())


## A state whose quests of the day are drawn, all claimed when `claimed`.
func _state(claimed := true, day := "2026-12-01") -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 20
	data["dailies"] = {"day": day, "chest": false, "quests": [
			{"id": "win_any", "progress": 5, "claimed": claimed},
			{"id": "flawless", "progress": 2, "claimed": true}]}
	return PlayerState.from_dict(data)


func _money(state: PlayerState) -> Array:
	return PAID.keys().map(func(id: String) -> int: return state.get_currency(id))


func test_the_chest_waits_for_every_claim() -> void:
	var state := _state(false)
	assert_false(_dailies.chest_ready(state))
	assert_eq(_dailies.open_chest(state, NOW), {})
	assert_eq(_money(state), [0, 0, 0])


func test_it_opens_once() -> void:
	var state := _state()
	assert_true(_dailies.chest_ready(state))
	assert_eq(_dailies.open_chest(state, NOW), PAID)
	assert_eq(_money(state), [20, 2, 2])
	assert_false(_dailies.chest_ready(state))
	assert_eq(_dailies.open_chest(state, NOW), {})
	assert_eq(_money(state), [20, 2, 2])
	assert_true(PlayerState.from_dict(state.to_dict()).get_dailies()["chest"], "saved")


func test_a_closed_chest_is_given_at_the_day_change() -> void:
	var state := _state()
	assert_true(_dailies.refresh(state, "2026-12-02", Rng.new(1), NOW))
	assert_eq(_dailies.chest_given, PAID)
	assert_eq(_money(state), [20, 2, 2])
	assert_false(state.get_dailies()["chest"], "the new day's chest")


func test_nothing_is_given_for_an_opened_or_unfinished_one() -> void:
	var opened := _state()
	_dailies.open_chest(opened, NOW)
	_dailies.refresh(opened, "2026-12-02", Rng.new(1), NOW)
	assert_eq(_dailies.chest_given, {})
	assert_eq(_money(opened), [20, 2, 2])
	var unfinished := _state(false)
	_dailies.refresh(unfinished, "2026-12-02", Rng.new(1), NOW)
	assert_eq(_dailies.chest_given, {})


func test_an_older_save_has_a_closed_chest() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(V15_PATH))
	var migrated := PlayerState.migrate(data)
	assert_eq(PlayerState.validate(migrated), PackedStringArray())
	assert_eq(migrated["version"], PlayerState.VERSION)
	assert_false(migrated["dailies"]["chest"])
