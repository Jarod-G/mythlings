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


func _wearing(rarity: String, slots: Array) -> Dictionary:
	var models := {"hat": "duelist_hat", "robe": "healer_robe"}
	var gear := StorytellerGear.load_from(DataLoader.new())
	for model in gear.models():
		models[gear.slot_of(model)] = model
	var equipped := {}
	for slot: String in slots:
		equipped[slot] = "%s:%s:2" % [models[slot], rarity]
	var profile := _profile()
	profile["storyteller"] = {"look": "default", "equipped": equipped}
	return profile


func test_full_gear_has_an_aura_and_a_tap_lists_it() -> void:
	var popup := _popup()
	popup.show_profile(_wearing("epic", PlayerState.GEAR_SLOTS))
	assert_true(popup.is_storyteller_shown())
	assert_eq(popup.get_islet().get_aura_rarity(), "epic")
	assert_eq(popup.get_gear_lines().size(), 5)
	assert_string_contains(popup.get_gear_lines()[0], "+2")
	popup.get_stage_button().pressed.emit()
	assert_false(popup.get_islet().visible)


func test_partial_gear_has_no_aura_and_no_key_shows_nothing() -> void:
	var popup := _popup()
	popup.show_profile(_wearing("epic", ["hat"]))
	assert_eq(popup.get_islet().get_aura_rarity(), "")
	assert_eq(popup.get_gear_lines().size(), 1)
	popup.show_profile(_profile())
	assert_false(popup.is_storyteller_shown())
	assert_eq(popup.get_gear_lines().size(), 0)


## #780: the popup shows the camp of that player's rank.
func test_the_camp_of_the_player() -> void:
	var popup := _popup()
	popup.show_profile(_profile())
	assert_string_ends_with(popup.get_camp_art(), "camp.png")
	var far := _profile()
	far["rank"] = 40
	popup.show_profile(far)
	assert_string_ends_with(popup.get_camp_art(), "camp_tower.png")
