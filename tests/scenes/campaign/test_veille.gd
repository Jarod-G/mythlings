extends GutTest
## #639: the battery saver over the auto mode.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]
const LEVEL := "dunes_01"

var _main: Control
var _state: PlayerState
## Every keep-screen-on call of the game.
var _kept: Array[bool] = []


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
	_main._auto.keep_on = func(on: bool) -> void: _kept.append(on)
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




func _veille() -> VeilleScreen:
	_main.enter_veille()
	return _main.get_veille()


func before_each() -> void:
	_kept.clear()


func after_each() -> void:
	if _main and _main.get_veille():
		_main.get_veille().wake()
	VeilleScreen.set_automatic(true)


func test_the_result_button_dims_and_a_tap_wakes() -> void:
	await _open()
	var result := await _auto_fight()
	var fps := Engine.max_fps
	result.get_veille_button().pressed.emit()
	var veille: VeilleScreen = _main.get_veille()
	assert_true(veille.is_active())
	assert_eq(Engine.max_fps, VeilleScreen.MAX_FPS)
	assert_true(OS.low_processor_usage_mode)
	assert_false(_main.get_fight().visible, "nothing of the fight is drawn")
	assert_string_contains(veille.get_texts()[1], "Combat 1")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	veille._gui_input(tap)
	assert_false(veille.is_active())
	assert_eq(Engine.max_fps, fps)
	assert_false(OS.low_processor_usage_mode)
	assert_true(_main.get_fight().visible)


func test_it_dims_by_itself_after_a_short_while_without_a_touch_unless_turned_off() -> void:
	await _open()
	await _auto_fight()
	VeilleScreen.set_automatic(false)
	_main._process(VeilleScreen.IDLE_SECONDS + 1.0)
	assert_null(_main.get_veille())
	VeilleScreen.set_automatic(true)
	_main._input(InputEventScreenTouch.new())
	_main._process(VeilleScreen.IDLE_SECONDS - 1.0)
	_main._input(InputEventScreenTouch.new())
	_main._process(2.0)
	assert_null(_main.get_veille(), "the touch started the wait again")
	_main._process(VeilleScreen.IDLE_SECONDS)
	assert_true(_main.get_veille().is_active())


func test_the_fights_go_on_in_the_dark_and_are_counted() -> void:
	await _open()
	var result := await _auto_fight()
	var veille := _veille()
	veille.wake()
	assert_eq(_kept, [false, true] as Array[bool], "waking does not release the screen")
	veille = _veille()
	result.auto_continue.emit()
	await _finish()
	assert_false(_main.get_fight().visible)
	assert_string_contains(veille.get_texts()[1], "Combat 2")


func test_an_end_says_why_and_lets_the_phone_sleep() -> void:
	await _open()
	await _auto_fight()
	var veille := _veille()
	_main._after_auto_fight([], false)
	assert_eq(veille.get_texts()[4], "Auto arrêté : défaite.")
	assert_eq(_kept, [false, true, false] as Array[bool])
	veille.wake()
	assert_eq(_kept, [false, true, false] as Array[bool], "not released twice")


func test_leaving_the_app_stops_the_auto() -> void:
	await _open()
	await _auto_fight()
	var veille := _veille()
	_main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_eq(veille.get_texts()[4], "Auto arrêté.")


## #672: held for the whole run, whatever ends it.
func test_the_screen_stays_on_until_the_auto_ends() -> void:
	await _open()
	assert_eq(_kept, [false] as Array[bool], "a phone sleeps as usual outside auto")
	await _auto_fight()
	assert_eq(_kept.back(), true)
	_main._stop_auto()
	assert_eq(_kept, [false, true, false] as Array[bool], "player stop")


func test_leaving_the_fight_releases_the_screen() -> void:
	await _open()
	await _auto_fight()
	_main.show_home()
	assert_eq(_kept, [false, true, false] as Array[bool])


func test_the_setting_is_in_the_settings() -> void:
	await _open()
	assert_true(_main.get_home().get_veille_toggle().button_pressed)


## #649: a still picture, the block in the middle of the screen.
func test_nothing_moves_and_the_block_is_centred() -> void:
	await _open()
	await _auto_fight()
	var veille := _veille()
	await wait_process_frames(3)
	var block: Control = veille.find_children("*", "VBoxContainer", true, false)[0]
	var before := []
	for node: Control in veille.find_children("*", "Control", true, false):
		before.append([node.get_global_rect(), node.scale])
	assert_almost_eq(block.get_global_rect().get_center(), veille.get_global_rect().get_center(),
			Vector2.ONE)
	veille._process(30.0)
	await wait_process_frames(3)
	var after := []
	for node: Control in veille.find_children("*", "Control", true, false):
		after.append([node.get_global_rect(), node.scale])
	assert_eq(after, before)
	assert_string_contains(veille.get_texts()[3], "0:3")


## Plays the run, without a touch, up to its 15th fight.
func _to_the_pause() -> ResultScreen:
	var result := await _auto_fight()
	for i in 14:
		result.auto_continue.emit()
		result = await _finish()
	return result


## #1021
func test_after_15_fights_the_result_waits_for_a_touch() -> void:
	await _open()
	var result := await _to_the_pause()
	assert_string_contains(result.get_auto_text(), "Combat 15 / 15")
	assert_eq(result.get_auto_status_text(), "15 combats faits. Touchez pour continuer.")
	assert_false(result.is_auto_counting())
	assert_true(result.get_auto_resume_button().visible)
	assert_true(result.get_auto_stop_button().visible)
	assert_false(result.get_next_button().visible)
	assert_false(result.get_continue_button().visible)
	assert_eq(_kept.back(), false, "the phone may sleep")
	_main._process(VeilleScreen.IDLE_SECONDS + 1.0)
	assert_null(_main.get_veille(), "no dimming while paused")
	var fight: Node = _main.get_fight()
	result.auto_continue.emit()
	assert_same(_main.get_fight(), fight, "no 16th fight by itself")
	result.get_auto_resume_button().pressed.emit()
	result = await _finish()
	assert_string_contains(result.get_auto_text(), "Combat 16 / 30")
	assert_true(result.is_auto_counting())
	assert_false(result.get_auto_resume_button().visible)
	assert_eq(_kept.back(), true)


func test_stop_or_leaving_the_app_at_the_pause_ends_the_run() -> void:
	await _open()
	var result := await _to_the_pause()
	var gains := result.get_auto_text()
	_main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_eq(result.get_auto_status_text(), "Auto arrêté.")
	assert_false(result.get_auto_resume_button().visible)
	assert_true(result.get_next_button().visible or result.get_continue_button().visible,
			"the exits are back")
	assert_eq(result.get_auto_text(), gains, "nothing lost, nothing twice")
	assert_eq(_kept, [false, true, false] as Array[bool])


func test_in_the_dark_the_pause_waits_for_a_touch_that_only_wakes() -> void:
	await _open()
	var result := await _auto_fight()
	var veille := _veille()
	for i in 14:
		result.auto_continue.emit()
		result = await _finish()
	assert_string_contains(veille.get_texts()[1], "Combat 15 / 15")
	assert_eq(veille.get_texts()[4], "15 combats faits. Touchez pour continuer.")
	assert_eq(_kept.back(), false)
	var fight: Node = _main.get_fight()
	veille.wake()
	assert_same(_main.get_fight(), fight)
	assert_true(result.get_auto_resume_button().visible)
	assert_false(result.is_auto_counting())
