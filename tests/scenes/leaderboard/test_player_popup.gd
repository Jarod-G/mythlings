extends GutTest
## E6-43: the profile popup of a leaderboard.

const DIR := "user://test_player_popup"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _profile(ok := true) -> Dictionary:
	if not ok:
		return {"ok": false}
	return {"ok": true, "pseudo": "Lune", "avatar": 0, "rank": 12, "captured": 34, "title_id": "",
			"team": [{"id": "ember_fox", "level": 20, "stars": 2}, {"id": "gone", "level": 1, "stars": 0}]}


func _popup() -> PlayerPopup:
	var popup := PlayerPopup.new()
	add_child_autofree(popup)
	return popup


func test_loading_then_the_profile() -> void:
	var popup := _popup()
	popup.show_loading("Lune", false)
	assert_eq(popup.get_info_text(), tr("ui.leaderboard.loading"))
	assert_false(popup.get_edit_button().visible)
	popup.show_profile(_profile())
	assert_string_contains(popup.get_info_text(), "34 /")
	assert_eq(popup.get_team_size(), 1, "an unknown monster is skipped")


func test_an_error_says_so_and_my_row_offers_editing() -> void:
	var popup := _popup()
	popup.show_loading("Moi", true)
	popup.show_profile(_profile(false))
	assert_eq(popup.get_info_text(), tr("ui.player.unavailable"))
	assert_true(popup.get_edit_button().visible)
	watch_signals(popup)
	popup.get_edit_button().pressed.emit()
	assert_signal_emitted(popup, "edit_requested")
	assert_false(popup.visible)
