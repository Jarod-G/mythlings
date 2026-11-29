extends GutTest
## E6-12: the name screen, from the settings and once after the first campaign win.

const MAIN := "res://scenes/main.tscn"
const PATH := "user://test_name_popup.json"
const NOW := 1796083200

var _main: Control
var _profile: PlayerProfile


func before_each() -> void:
	DirAccess.remove_absolute(PATH)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


func _open(won := false, with_profile := true) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	if won:
		data["campaign"]["stars"]["dunes_01"] = 1
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	if with_profile:
		_profile = PlayerProfile.new(PseudoRules.load_from(DataLoader.new()), PATH)
		_main.profile = _profile
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)


func _popup() -> NamePopup:
	return _main.get_name_popup()


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _open_from_settings() -> void:
	_main.get_home().get_settings_button().pressed.emit()
	_main.get_home().get_name_button().pressed.emit()


func test_settings_show_the_name_and_change_it() -> void:
	await _open()
	var button: Button = _main.get_home().get_name_button()
	assert_true(button.visible)
	assert_string_contains(button.text, _profile.pseudo())
	_open_from_settings()
	assert_true(_popup().visible)
	assert_eq(_popup().get_name_field().text, _profile.pseudo())
	_popup().get_name_field().text = " Lune "
	_popup().get_confirm_button().pressed.emit()
	assert_false(_popup().visible)
	assert_eq(_profile.pseudo(), "Lune")
	assert_string_contains(button.text, "Lune")


func test_a_bad_name_shows_why() -> void:
	await _open()
	_open_from_settings()
	for entry: Array in [["ab", "length"], ["Lune!", "characters"], ["connard", "blocked"]]:
		_popup().get_name_field().text = entry[0]
		_popup().get_confirm_button().pressed.emit()
		assert_true(_popup().visible)
		assert_eq(_popup().get_error_text(), tr("ui.name.error_%s" % entry[1]))


func test_back_closes_the_screen_only() -> void:
	await _open()
	_open_from_settings()
	_back()
	assert_false(_popup().visible)
	assert_true(_main.get_home().is_settings_open())


func test_no_offer_before_the_first_win() -> void:
	await _open()
	_main.show_campaign()
	_main.show_home()
	assert_false(_popup().visible)
	assert_false(_profile.was_offered())


func test_the_name_is_offered_once_after_the_first_win() -> void:
	await _open(true)
	assert_false(_popup().visible, "not at launch")
	_main.show_campaign()
	assert_true(_popup().visible)
	assert_true(_profile.was_offered())
	_popup().get_later_button().pressed.emit()
	_main.show_home()
	_main.show_campaign()
	assert_false(_popup().visible)


func test_a_refusal_of_the_server_is_told() -> void:
	await _open()
	_profile.refused.emit()
	assert_true(_popup().visible)
	assert_eq(_popup().get_error_text(), tr("ui.name.error_server"))


func test_without_a_profile_there_is_no_name_button() -> void:
	await _open(true, false)
	assert_false(_main.get_home().get_name_button().visible)
	_main.show_campaign()
	assert_null(_main.get_name_popup())
