extends GutTest
## E10-39: a swipe on a tab screen goes along the bottom bar.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control


func before_each() -> void:
	Motion.set_reduced(true)
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.new_game(NOW)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func after_all() -> void:
	Motion.set_reduced(false)


func _mouse(pressed: bool, at: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	return event


func _swipe(dx: float, from := Vector2(220, 200)) -> void:
	_main._input(_mouse(true, from))
	_main._input(_mouse(false, from + Vector2(dx, 0)))
	await wait_process_frames(2)


func test_a_swipe_left_goes_to_the_next_tab_and_right_to_the_previous() -> void:
	assert_eq(_main.get_nav_bar().get_current(), "home")
	await _swipe(-150)
	assert_eq(_main.get_nav_bar().get_current(), "events")
	await _swipe(150)
	assert_eq(_main.get_nav_bar().get_current(), "home")
	await _swipe(150)
	assert_eq(_main.get_nav_bar().get_current(), "grimoire")


func test_a_short_drag_changes_nothing() -> void:
	await _swipe(-30)
	assert_eq(_main.get_nav_bar().get_current(), "home")


func test_the_ends_of_the_bar_stop_the_swipe() -> void:
	_main.show_tab("shop")
	await _swipe(-150)
	assert_eq(_main.get_nav_bar().get_current(), "shop")
	_main.show_tab("team")
	await _swipe(150)
	assert_eq(_main.get_nav_bar().get_current(), "storyteller")


func test_no_swipe_from_the_bar_or_over_a_popup() -> void:
	await _swipe(-150, Vector2(220, 620))
	assert_eq(_main.get_nav_bar().get_current(), "home")
	_main.get_home().get_settings_button().pressed.emit()
	await _swipe(-150)
	assert_eq(_main.get_nav_bar().get_current(), "home")


func test_no_swipe_while_dragging_in_the_team_screen() -> void:
	_main.show_tab("team")
	await wait_process_frames(2)
	_main._input(_mouse(true, Vector2(220, 200)))
	_main._swipe.cancel()  # what a started drag does
	_main._input(_mouse(false, Vector2(40, 200)))
	assert_eq(_main.get_nav_bar().get_current(), "storyteller")


func test_no_swipe_inside_the_monster_sheet() -> void:
	_main.show_tab("grimoire")
	await wait_process_frames(2)
	_main.get_grimoire().open_sheet("ember_fox")
	await _swipe(-150)
	assert_eq(_main.get_nav_bar().get_current(), "grimoire")
