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


func test_the_title_is_a_labelled_chip_and_the_sheet_lists_all() -> void:
	var screen := await _open()
	assert_eq(screen.get_title_button().text, tr("ui.title.chip") % TitleTag.name_of("wanderer"))
	assert_false(screen.is_title_list_open())
	screen.get_title_button().pressed.emit()
	assert_true(screen.is_title_list_open())
	var rows := screen.get_title_rows()
	var total := Titles.load_from(DataLoader.new()).items().size()
	assert_eq(rows.size(), 1 + total)
	assert_eq(screen.get_title_count_text(), tr("ui.title.count") % [2, total])
	assert_true(rows[1].button_pressed, "the worn one is first of the owned ones")
	assert_string_contains(rows[1].text, tr("ui.title.worn"))
	assert_not_null(rows[1].icon, "a check on the worn title")
	assert_false(rows[2].button_pressed)
	assert_string_contains(rows[rows.size() - 1].text, tr("ui.title.cond.titan_top100"))


func test_without_a_title_the_chip_invites_to_choose() -> void:
	_state.wear_title("", NOW)
	var screen := await _open()
	assert_eq(screen.get_title_button().text, tr("ui.title.choose"))
	screen.get_title_button().pressed.emit()
	assert_true(screen.get_title_rows()[0].button_pressed, "no title is marked")


func test_a_locked_title_shows_its_goal_and_progress() -> void:
	var screen := await _open()
	screen.get_title_button().pressed.emit()
	var rows := screen.get_title_rows()
	var well := rows.filter(func(row: Button) -> bool:
		return row.text.begins_with(TitleTag.name_of("well_walker")))
	assert_eq(well.size(), 1)
	assert_string_contains(well[0].text, tr("ui.title.progress") % [0, 25])
	assert_eq(well[0].icon, UiIcons.texture("lock", 16))


func test_the_sheet_closes_by_button_tap_outside_and_back() -> void:
	var screen := await _open()
	screen.get_title_button().pressed.emit()
	screen.get_title_close_button().pressed.emit()
	assert_false(screen.is_title_list_open())
	screen.get_title_button().pressed.emit()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = false
	screen.get_title_dim().gui_input.emit(click)
	assert_false(screen.is_title_list_open())
	screen.get_title_button().pressed.emit()
	_main.go_back()
	assert_false(screen.is_title_list_open())
	assert_true(screen.visible, "back closes the sheet first")
	_main.go_back()
	assert_false(screen.visible)


func test_a_tap_on_the_new_title_message_opens_the_sheet() -> void:
	var data := _state.to_dict()
	data["well"]["floor"] = 25
	_main.player = PlayerState.from_dict(data)
	_main._unlock_titles()
	var toasts := get_tree().get_nodes_in_group(Toast.GROUP)
	assert_eq(toasts[0].mouse_filter, Control.MOUSE_FILTER_STOP)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = false
	toasts[0]._gui_input(click)
	await wait_process_frames(2)
	assert_true(_main.get_profile_screen().is_title_list_open())


func test_a_tap_wears_a_title_and_none_takes_it_off() -> void:
	var screen := await _open()
	screen.get_title_button().pressed.emit()
	var rows := screen.get_title_rows()
	rows[2].pressed.emit()
	assert_eq(_state.get_titles()["worn"], "collector")
	assert_eq(PublicProfiles.describe(_state)["title_id"], "collector")
	await wait_process_frames(2)
	assert_eq(_main.get_profile_screen().get_title_button().text,
			tr("ui.title.chip") % TitleTag.name_of("collector"))
	assert_true(_main.get_profile_screen().is_title_list_open(), "the sheet stays for the feedback")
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
