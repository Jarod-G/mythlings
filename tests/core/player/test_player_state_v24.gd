extends GutTest
## C3 v24 (#889): the switch of the awakened form.

const FIXTURE := "res://tests/fixtures/player/c3_v23_state.json"
const ID := "ember_fox"


func _v23() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))


func _state(stars: int) -> PlayerState:
	var data := PlayerState.new_game(0).to_dict()
	data["monsters"][ID] = {"level": 1, "stars": stars, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": 0}
	return PlayerState.from_dict(data)


func test_an_old_save_shows_the_form() -> void:
	var state := PlayerState.from_dict(_v23())
	assert_not_null(state)
	for id: String in state.get_monster_ids():
		assert_true(state.get_monster(id)["awakened_shown"], id)


func test_the_switch_needs_the_last_star() -> void:
	var state := _state(PlayerState.STARS_MAX - 1)
	assert_false(state.set_awakened_shown(ID, false, 1))
	assert_true(state.get_monster(ID)["awakened_shown"])
	assert_false(state.set_awakened_shown("tide_sprite", false, 1))


func test_the_switch_is_kept() -> void:
	var state := _state(PlayerState.STARS_MAX)
	assert_true(state.set_awakened_shown(ID, false, 1))
	var again := PlayerState.from_dict(state.to_dict())
	assert_false(again.get_monster(ID)["awakened_shown"])


func test_a_bad_value_is_refused() -> void:
	var data := _state(0).to_dict()
	data["monsters"][ID]["awakened_shown"] = "yes"
	assert_null(PlayerState.from_dict(data))
