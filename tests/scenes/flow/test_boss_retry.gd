extends GutTest
## #680: the Titan / Echo result offers another attempt while one is left, else leads to the Events.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 10
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 30, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	for id in Campaign.load_from(DataLoader.new()).region_level_ids("amber_dunes"):
		data["campaign"]["stars"][id] = 1
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)


func _attempt(boss: String) -> ResultScreen:
	_main.show_boss_placement(boss)
	await wait_process_frames(1)
	_main.get_placement().get_confirm_button().pressed.emit()
	await wait_process_frames(1)
	return _main.get_fight().get_result_screen()


func test_an_attempt_left_offers_a_retry_opening_the_placement() -> void:
	for boss: String in [BossScreen.ECHO, BossScreen.TITAN]:
		_main.show_tab(boss)
		var result := await _attempt(boss)
		var left: int = _main.get_boss().attempts_left(boss)
		assert_gt(left, 0, boss)
		assert_true(result.get_next_button().visible, boss)
		assert_string_contains(result.get_next_button().text, str(left))
		assert_false(result.get_continue_button().visible, boss)
		assert_false(result.get_edit_team_button().visible, boss)
		result.get_next_button().pressed.emit()
		await wait_process_frames(1)
		assert_null(_main.get_fight(), boss)
		assert_true(_main.get_placement().visible, boss)
		assert_eq(_main.get_placement_level(), boss)


func test_continue_beside_the_retry_goes_to_the_events() -> void:
	_main.show_tab(BossScreen.ECHO)
	var result := await _attempt(BossScreen.ECHO)
	result.get_leave_button().pressed.emit()
	await wait_process_frames(1)
	assert_true(_main.get_events().visible)
	assert_false(_main.is_home_shown())


func test_no_attempt_left_only_continues_to_the_events() -> void:
	_main.show_tab(BossScreen.ECHO)
	var result := await _attempt(BossScreen.ECHO)
	while _main.get_boss().attempts_left(BossScreen.ECHO) > 0:
		result = await _attempt(BossScreen.ECHO)
	assert_false(result.get_next_button().visible)
	assert_true(result.get_continue_button().visible)
	result.get_continue_button().pressed.emit()
	await wait_process_frames(1)
	assert_true(_main.get_events().visible)
