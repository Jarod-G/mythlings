extends GutTest
## E10-12: the "reduce motion" setting and the moves it stops.

const DIR := "user://test_motion"
const PATH := DIR + "/settings.cfg"

var _frame: Control


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	Motion.path = PATH
	Motion.load_setting()
	_frame = Control.new()
	_frame.size = Vector2(360, 640)
	add_child_autofree(_frame)


func after_all() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(DIR)
	Motion.path = Motion.DEFAULT_PATH
	Motion.load_setting()


func _button() -> Button:
	var button := Button.new()
	button.size = Vector2(100, 48)
	_frame.add_child(button)
	return button


func test_motion_is_on_by_default_and_the_setting_is_kept() -> void:
	assert_false(Motion.is_reduced())
	Motion.set_reduced(true)
	Motion.load_setting()
	assert_true(Motion.is_reduced())


func test_the_setting_keeps_the_audio_ones() -> void:
	var audio := AudioSettings.new(PATH)
	audio.music = false
	audio.save_settings()
	Motion.set_reduced(true)
	audio = AudioSettings.new(PATH)
	audio.load_settings()
	assert_false(audio.music)


func test_a_button_squashes_while_held() -> void:
	var button := _button()
	Motion.press(button)
	await wait_seconds(Motion.PRESS_SECONDS * 2)
	assert_almost_eq(button.offset_transform_scale.x, Motion.PRESS_SCALE, 0.001)
	Motion.release(button)
	await wait_seconds(Motion.PRESS_SECONDS * 4)
	assert_almost_eq(button.offset_transform_scale.x, 1.0, 0.001)


func test_reduced_motion_keeps_everything_still() -> void:
	Motion.set_reduced(true)
	var button := _button()
	for move: Callable in [Motion.press, Motion.pulse, Motion.pop_in, Motion.hop, Motion.wiggle]:
		move.call(button)
		await wait_process_frames(3)
		assert_eq(button.offset_transform_scale, Vector2.ONE, str(move))
		assert_eq(button.offset_transform_position, Vector2.ZERO, str(move))
		assert_eq(button.offset_transform_rotation, 0.0, str(move))
	Motion.sparkle(button)
	Motion.fly(UiIcons.texture("currency_gold"), Vector2.ZERO, button)
	assert_eq(button.get_child_count(true), 0)


func test_the_setting_stops_and_restarts_endless_moves() -> void:
	var button := _button()
	Motion.pulse(button)
	await wait_seconds(0.2)
	assert_gt(button.offset_transform_scale.x, 1.0)
	Motion.set_reduced(true, get_tree())
	await wait_process_frames(2)
	assert_eq(button.offset_transform_scale, Vector2.ONE)
	Motion.set_reduced(false, get_tree())
	await wait_seconds(0.2)
	assert_gt(button.offset_transform_scale.x, 1.0)


func test_reduced_motion_stops_the_shake_and_the_flash() -> void:
	Motion.set_reduced(true)
	var body := Control.new()
	_frame.add_child(body)
	var motion := UnitMotion.new(body)
	motion.recoil(1.0)
	assert_false(motion.is_moving())
	var effects := MonsterEffects.new()
	effects.flash = 1.0
	assert_eq(effects.flash, 0.0)


func test_sparks_leave_then_vanish() -> void:
	var button := _button()
	Motion.sparkle(button)
	assert_eq(button.get_child_count(true), Motion.SPARKS)
	await wait_seconds(Motion.SPARK_SECONDS + 0.2)
	assert_eq(button.get_child_count(true), 0)


func test_the_director_reaches_buttons_added_later() -> void:
	var director := MotionDirector.new()
	_frame.add_child(director)
	director.watch(_frame)
	var button := _button()
	button.button_down.emit()
	await wait_seconds(Motion.PRESS_SECONDS * 2)
	assert_lt(button.offset_transform_scale.x, 1.0)


func test_a_counter_ticks_up_to_its_gain() -> void:
	var chip := CurrencyChip.new()
	_frame.add_child(chip)
	chip.show_amount("gold", 10)
	chip.show_amount("gold", 500)
	assert_eq(chip.get_amount_text(), "500", "what it is going to show")
	await wait_seconds(CurrencyChip.TICK_SECONDS + 0.2)
	assert_eq(chip.get_shown_text(), "500")


func test_the_settings_switch_reduces_motion() -> void:
	var home: HomeScreen = load("res://scenes/home/home_screen.tscn").instantiate()
	_frame.add_child(home)
	var toggle: CheckButton = home.get_motion_toggle()
	assert_false(toggle.button_pressed)
	toggle.button_pressed = true
	assert_true(Motion.is_reduced())
