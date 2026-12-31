extends GutTest
## E5-2: campaign map, level panel with captures and sweep, then placement and fight.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control
var _screen: CampaignScreen
var _state: PlayerState


## Opens the map for a player of `level` monsters who won the levels of `stars`.
func _open(stars := {}, level := 30, team_size := 5) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": level, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		if i < team_size:
			data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	data["campaign"]["stars"] = stars
	_state = PlayerState.from_dict(data)
	assert_not_null(_state)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.get_play_button().pressed.emit()
	_screen = _main.get_campaign()
	await wait_process_frames(2)


func _panel() -> LevelPanel:
	return _screen.get_level_panel()


func _start(level_id: String) -> PlacementScreen:
	_screen.get_cell(level_id).pressed.emit()
	_panel().get_fight_button().pressed.emit()
	return _main.get_placement()


## A sheet part with a z_index would show through a screen opened over the campaign.
func test_nothing_of_the_sheet_wins_over_another_screen() -> void:
	await _open({"dunes_01": 3})
	_screen.get_cell("dunes_01").pressed.emit()
	for node: Node in _panel().find_children("*", "Control", true, false):
		assert_eq((node as Control).z_index, 0, str(node.get_path()))
	assert_eq(_panel().get_preview().get_child(-1), _panel().get_team_button())
	_main.show_profile()
	assert_eq(_main.get_profile_screen().offset_bottom, 0.0, "no navigation bar here")


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_four_regions_of_twenty_levels() -> void:
	var stars := {}
	for id: String in Campaign.load_from(DataLoader.new()).level_ids():
		stars[id] = 3
	await _open(stars)
	assert_eq(_screen.get_region_ids().size(), 4)
	for region: String in _screen.get_region_ids():
		_screen.show_region(region)
		assert_eq(_screen.get_shown_level_ids().size(), 20, region)


## #542, #807: the four region cards stay whole inside the screen.
func test_region_cards_are_whole_and_on_screen() -> void:
	await _open()
	_screen.get_region_title_button().pressed.emit()
	await wait_process_frames(2)
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	for region: String in _screen.get_region_ids():
		var button := _screen.get_region_button(region)
		assert_true(screen.encloses(button.get_global_rect()), region)
		assert_gte(button.size.y, 44.0, region)


func test_stars_and_locks() -> void:
	await _open({"dunes_01": 2})
	assert_eq(_screen.get_cell("dunes_01").stars, 2)
	assert_false(_screen.get_cell("dunes_01").locked)
	assert_eq(_screen.get_cell("dunes_02").stars, 0)
	assert_false(_screen.get_cell("dunes_02").locked)
	assert_true(_screen.get_cell("dunes_03").locked)


func test_opens_on_the_region_in_progress() -> void:
	var stars := {}
	for i in range(1, 21):
		stars["dunes_%02d" % i] = 1
	await _open(stars)
	for id: String in _screen.get_shown_level_ids():
		assert_eq(_screen.get_campaign().level(id)["region"], "deep_archipelago")


func test_the_panel_lists_captures_with_their_thread() -> void:
	await _open()
	_screen.get_cell("dunes_01").pressed.emit()
	assert_true(_panel().visible)
	assert_eq(_panel().get_capture_ids(), ["ember_fox", "moss_toad"])
	var text := _panel().get_capture_text("moss_toad")
	assert_string_contains(text, "10 % par victoire")
	assert_string_contains(text, "Fil 0 / 30")
	assert_false(_panel().get_sweep_button().visible)


func test_sweep_a_three_star_level() -> void:
	await _open({"dunes_01": 3})
	_screen.get_cell("dunes_01").pressed.emit()
	var sweep := _panel().get_sweep_button()
	assert_true(sweep.visible)
	assert_string_contains(sweep.text, "30 / 30")
	sweep.pressed.emit()
	assert_string_contains(sweep.text, "29 / 30")
	assert_eq(_state.get_currency("gold"), 24)
	await wait_seconds(LevelPanel.COUNT_SECONDS + 0.2)
	assert_eq(_panel().get_gain_text("gold"), "+24")


func test_sweep_is_disabled_with_none_left() -> void:
	await _open({"dunes_01": 3})
	for i in 30:
		_state.count_sweep(GameDay.of(NOW), NOW)
	_screen.get_cell("dunes_01").pressed.emit()
	assert_true(_panel().get_sweep_button().disabled)


func test_an_incomplete_team_cannot_start() -> void:
	await _open({}, 1, 4)
	_screen.get_cell("dunes_01").pressed.emit()
	assert_string_contains(_panel().get_fight_button().text, "Équipe de 5")
	assert_true(_panel().get_auto_button().disabled)
	_panel().get_fight_button().pressed.emit()
	assert_true(_main.get_placement().visible, "the button leads to the team")


func test_fight_goes_through_placement_with_the_saved_team() -> void:
	await _open()
	var placement := _start("dunes_01")
	assert_true(placement.visible)
	assert_false(_screen.visible)
	assert_true(placement.board.is_complete())
	placement.confirm()
	assert_not_null(_main.get_fight())
	assert_gt(_state.get_level_stars("dunes_01"), 0)
	assert_gt(_state.get_currency("gold"), 0)


func test_the_placement_is_saved_as_the_team() -> void:
	await _open()
	var placement := _start("dunes_01")
	placement.drop(placement.get_cell(1, 2), 0)
	placement.confirm()
	var fox: Dictionary = _state.get_team().filter(
			func(unit: Dictionary) -> bool: return unit["monster_id"] == "ember_fox")[0]
	assert_eq([int(fox["row"]), int(fox["col"])], [1, 2])


func test_back_goes_up_one_screen() -> void:
	await _open()
	var placement := _start("dunes_01")
	_main.get_dialogue().skip()  # the level opens with story lines (E5-9)
	placement.confirm()
	_main.get_fight().get_replay().skip_to_result()
	_back()
	assert_null(_main.get_fight())
	_main.get_dialogue().skip()  # and its first win is followed by more (#1036)
	assert_true(_main.get_placement().visible)
	_back()
	assert_true(_screen.visible)
	assert_true(_panel().visible)
	_back()
	assert_false(_panel().visible)
	_back()
	assert_false(_screen.visible)
	assert_true(_main.is_home_shown())


func test_a_titan_shows_the_cap_it_brings() -> void:
	var panel: LevelPanel = preload("res://scenes/campaign/level_panel.tscn").instantiate()
	add_child_autofree(panel)
	var loader := DataLoader.new()
	panel.setup(loader, Campaign.load_from(loader))
	var state := PlayerState.new_game(0)
	panel.show_level("dunes_20", state, "2026-12-23")
	assert_string_contains(panel.get_info_text(), tr("ui.level_cap.promise") % 35)
	state.record_level_stars("dunes_20", 1, 0)
	panel.show_level("dunes_20", state, "2026-12-23")
	assert_eq(panel.get_info_text().find(tr("ui.level_cap.promise") % 35), -1)


func test_the_panel_shows_both_sides_and_the_gains() -> void:
	await _open()
	_screen.get_cell("dunes_01").pressed.emit()
	assert_eq(_panel().get_preview().get_portraits(0).size(), 5)
	assert_eq(_panel().get_preview().get_portraits(1).size(), 2)
	assert_eq(_panel().get_gain_text("gold"), "24")
	assert_eq(_panel().get_gain_text("souls"), _panel().get_gain_text("xp"))
	assert_false(_panel().get_auto_button().get_parent().visible, "not won: no choice")


func test_auto_turns_the_button_into_a_loop() -> void:
	await _open({"dunes_01": 1})
	_screen.get_cell("dunes_01").pressed.emit()
	assert_eq(_panel().get_fight_button().text, tr("ui.campaign.fight"))
	_panel().get_auto_button().button_pressed = true
	assert_eq(_panel().get_fight_button().text, tr("ui.campaign.fight_loop"))
	_panel().get_team_button().pressed.emit()
	assert_true(_main.get_placement().visible)


func test_the_panel_never_overflows() -> void:
	var stars := {}
	var levels := Campaign.load_from(DataLoader.new()).level_ids()
	for id: String in levels:
		stars[id] = 3
	await _open(stars)
	for id: String in levels:
		_panel().show_level(id, _state, GameDay.of(NOW))
		await wait_process_frames(1)
		var least := _panel().get_combined_minimum_size()
		assert_lt(least.x, 360.1, "%s is too wide: %s" % [id, least])
		assert_lt(least.y, 640.1, "%s is too tall: %s" % [id, least])
