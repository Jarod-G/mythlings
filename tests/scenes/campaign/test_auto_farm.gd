extends GutTest
## E10-50: the auto mode of a won level repeats the fight by itself.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]
const LEVEL := "dunes_01"

var _main: Control
var _state: PlayerState


func _open(level := 30, stars := {LEVEL: 3}) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	# Owning everything, so that no capture is a new monster (that one stops the mode).
	for id in MonsterCatalog.load_from(DataLoader.new()).ids():
		data["monsters"][id] = {"level": level, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": level, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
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
	await wait_process_frames(2)


## Ticks Auto on the level panel, fights and returns the result screen once it shows.
func _auto_fight(level := LEVEL) -> ResultScreen:
	var screen: CampaignScreen = _main.get_campaign()
	screen.get_cell(level).pressed.emit()
	var panel := screen.get_level_panel()
	panel.get_auto_button().button_pressed = true
	panel.get_fight_button().pressed.emit()
	_main.get_placement().confirm()
	return await _finish()


func _finish() -> ResultScreen:
	_main.get_fight().get_replay().skip_to_result()
	var result: ResultScreen = _main.get_fight().get_result_screen()
	await wait_until(func() -> bool: return result.visible, 5.0)
	return result


func test_auto_is_offered_on_won_levels_only() -> void:
	await _open(30, {})
	var screen: CampaignScreen = _main.get_campaign()
	screen.get_cell(LEVEL).pressed.emit()
	assert_false(screen.get_level_panel().get_auto_button().visible)
	screen.close_level()


func test_a_win_counts_and_waits_three_seconds_before_the_next_fight() -> void:
	await _open()
	var result := await _auto_fight()
	assert_string_contains(result.get_auto_text(), "Combat 1")
	assert_true(result.is_auto_counting())
	assert_string_contains(result.get_auto_status_text(), "Prochain combat")


func test_the_countdown_restarts_the_same_level_with_the_same_team() -> void:
	await _open()
	var result := await _auto_fight()
	var team := _state.get_team().duplicate(true)
	result.auto_continue.emit()
	var next := await _finish()
	assert_string_contains(next.get_auto_text(), "Combat 2")
	assert_eq(_state.get_team(), team)
	assert_gt(_state.get_currency("gold"), 0)


func test_gains_add_up() -> void:
	await _open()
	var result := await _auto_fight()
	var first := result.get_auto_text()
	assert_string_contains(first, "Gains cumulés")
	result.auto_continue.emit()
	var next := await _finish()
	assert_ne(next.get_auto_text(), first)


func test_the_stop_button_ends_it_and_keeps_the_counter() -> void:
	await _open()
	var result := await _auto_fight()
	result.get_auto_stop_button().pressed.emit()
	assert_false(result.is_auto_counting())
	assert_eq(result.get_auto_status_text(), "Auto arrêté.")
	assert_string_contains(result.get_auto_text(), "Combat 1")


func test_a_defeat_stops_it() -> void:
	await _open()
	var result := await _auto_fight()
	_main._after_auto_fight([], false)
	assert_false(result.is_auto_counting())
	assert_eq(result.get_auto_status_text(), "Auto arrêté : défaite.")
	assert_string_contains(result.get_auto_text(), "Combat 2")


func test_leaving_ends_it() -> void:
	await _open()
	var result := await _auto_fight()
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait_process_frames(2)
	assert_null(_main.get_fight())
	assert_false(_main.get_nav_bar().get_current() == "", "back on a screen of the bar")


func test_without_the_toggle_nothing_repeats() -> void:
	await _open()
	var screen: CampaignScreen = _main.get_campaign()
	screen.get_cell(LEVEL).pressed.emit()
	screen.get_level_panel().get_fight_button().pressed.emit()
	_main.get_placement().confirm()
	var result := await _finish()
	assert_eq(result.get_auto_text(), "")


func test_the_countdown_really_starts_the_next_fight_after_three_seconds() -> void:
	await _open()
	await _auto_fight()
	var first_id: int = _main.get_fight().get_instance_id()
	await wait_until(func() -> bool:
		return _main.get_fight() != null and _main.get_fight().get_instance_id() != first_id, 6.0)
	assert_ne(_main.get_fight().get_instance_id(), first_id)
	_main.get_fight().get_replay().skip_to_result()
	var next: ResultScreen = _main.get_fight().get_result_screen()
	await wait_until(func() -> bool: return next.visible, 5.0)
	assert_string_contains(next.get_auto_text(), "Combat 2")


func test_a_rewatch_is_not_cut_by_the_next_fight_and_the_countdown_restarts_after_it() -> void:
	await _open()
	var result := await _auto_fight()
	var fight_id: int = _main.get_fight().get_instance_id()
	result.get_replay_button().pressed.emit()
	assert_false(result.is_auto_counting(), "the countdown stops with the replay")
	await wait_seconds(ResultScreen.AUTO_SECONDS + 1.0)
	assert_eq(_main.get_fight().get_instance_id(), fight_id, "no new fight during the rewatch")
	_main.get_fight().get_replay().skip_to_result()
	await wait_until(func() -> bool: return result.visible, 5.0)
	assert_true(result.is_auto_counting(), "it counts down again on the result")
	assert_string_contains(result.get_auto_status_text(), "3")
