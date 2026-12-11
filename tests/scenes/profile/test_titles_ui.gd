extends GutTest
## E6-42: the title picker of the profile, the title in the public popup and in a leaderboard row.

const MAIN := "res://scenes/main.tscn"
const DIR := "user://test_titles_ui"
const NOW := 1796083200

var _main: Control
var _state: PlayerState


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var data := PlayerState.new_game(NOW).to_dict()
	data["titles"] = {"owned": ["wanderer", "collector"], "worn": "wanderer"}
	_state = PlayerState.from_dict(data)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.profile = PlayerProfile.new(PseudoRules.load_from(DataLoader.new()), DIR + "/profile.json")
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)


func after_all() -> void:
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
	DirAccess.remove_absolute(DIR)


func _open() -> ProfileScreen:
	_main.get_home().get_profile_button().pressed.emit()
	await wait_process_frames(2)
	return _main.get_profile_screen()


func test_the_profile_shows_the_worn_title_and_lists_all() -> void:
	var screen := await _open()
	assert_eq(screen.get_title_button().text, TitleTag.name_of("wanderer"))
	assert_false(screen.is_title_list_open())
	screen.get_title_button().pressed.emit()
	assert_true(screen.is_title_list_open())
	var rows := screen.get_title_rows()
	assert_eq(rows.size(), 1 + Titles.load_from(DataLoader.new()).items().size())
	assert_true(rows[2].button_pressed, "the worn one (second in the file) is pressed")
	assert_string_contains(rows[rows.size() - 1].text, tr("ui.title.cond.titan_top100"))


func test_a_tap_wears_a_title_and_none_takes_it_off() -> void:
	var screen := await _open()
	screen.get_title_button().pressed.emit()
	var rows := screen.get_title_rows()
	var collector := Titles.load_from(DataLoader.new()).items().map(
			func(row: Dictionary) -> String: return row["id"]).find("collector")
	rows[1 + collector].pressed.emit()
	assert_eq(_state.get_titles()["worn"], "collector")
	assert_eq(PublicProfiles.describe(_state)["title_id"], "collector")
	await wait_process_frames(2)
	assert_eq(_main.get_profile_screen().get_title_button().text, TitleTag.name_of("collector"))
	_main.get_profile_screen().get_title_button().pressed.emit()
	_main.get_profile_screen().get_title_rows()[0].pressed.emit()
	assert_eq(_state.get_titles()["worn"], "")


func test_a_locked_title_cannot_be_worn() -> void:
	var screen := await _open()
	screen.get_title_button().pressed.emit()
	var rows := screen.get_title_rows()
	rows[rows.size() - 1].pressed.emit()
	assert_eq(_state.get_titles()["worn"], "wanderer")


func test_a_title_reached_is_given_with_a_message() -> void:
	var data := _state.to_dict()
	data["well"]["floor"] = 25
	_main.player = PlayerState.from_dict(data)
	_main._unlock_titles()
	assert_true(_main.player.owns_title("well_walker"))
	assert_eq(get_tree().get_nodes_in_group(Toast.GROUP).size(), 1)


func test_the_popup_and_a_row_show_the_title() -> void:
	var popup := PlayerPopup.new()
	add_child_autofree(popup)
	popup.show_profile({"ok": true, "pseudo": "Lune", "avatar": 0, "rank": 3, "captured": 4,
			"title_id": "well_master", "team": []})
	assert_eq(popup.get_title_text(), TitleTag.name_of("well_master"))
	popup.show_profile({"ok": true, "pseudo": "Lune", "avatar": 0, "rank": 3, "captured": 4,
			"title_id": "from_the_future", "team": []})
	assert_eq(popup.get_title_text(), "", "an unknown id shows nothing")
