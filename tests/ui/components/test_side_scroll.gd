extends GutTest
## #251: sideways lists scroll with a drag and show where there is more.

var _row: GlossaryRow


func before_each() -> void:
	_row = GlossaryRow.new()
	_row.size = Vector2(200, 48)
	# Above the test runner's own interface, to get the real events.
	var layer := CanvasLayer.new()
	layer.layer = 128
	add_child_autofree(layer)
	layer.add_child(_row)
	_row.show_terms(["flame", "tide", "sylve", "rock", "storm", "frost"])
	await wait_process_frames(2)


func _press(x: float, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.global_position = Vector2(x, 24)
	_row._gui_input(event)


func _move(x: float) -> void:
	var event := InputEventMouseMotion.new()
	event.global_position = Vector2(x, 24)
	_row._gui_input(event)


func test_a_drag_scrolls_content_wider_than_the_view() -> void:
	assert_true(_row.has_more(1))
	assert_false(_row.has_more(-1))
	_press(150, true)
	_move(50)
	assert_eq(_row.scroll_horizontal, 100)
	assert_true(_row.has_more(-1))
	_press(50, false)
	_move(150)
	assert_eq(_row.scroll_horizontal, 100, "released: no more dragging")


func test_a_small_move_is_still_a_tap() -> void:
	_press(150, true)
	_move(145)
	assert_eq(_row.scroll_horizontal, 0)


func test_the_wheel_scrolls() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_WHEEL_DOWN
	event.pressed = true
	_row._gui_input(event)
	assert_eq(_row.scroll_horizontal, SideScroll.WHEEL_STEP)


func test_a_real_drag_on_a_button_scrolls_without_pressing_it() -> void:
	var button := _row.get_button("flame")
	watch_signals(button)
	var start := button.get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = start
	press.global_position = start
	get_viewport().push_input(press, true)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = start - Vector2(30, 0)
	motion.global_position = motion.position
	motion.relative = Vector2(-30, 0)
	get_viewport().push_input(motion, true)
	var release := press.duplicate()
	release.pressed = false
	release.position = motion.position
	release.global_position = motion.position
	get_viewport().push_input(release, true)
	assert_eq(_row.scroll_horizontal, 30)
	assert_signal_not_emitted(button, "pressed")


func test_the_bar_is_hidden() -> void:
	assert_false(_row.get_h_scroll_bar().visible)


## The engine's fades are the two textures it adds inside the container.
func _shown_fades() -> Array:
	return _row.get_children(true).filter(
			func(child: Node) -> bool: return child is TextureRect and child.visible)


func test_a_fade_marks_each_side_with_more() -> void:
	assert_eq(_shown_fades().size(), 1)
	_row.scroll_horizontal = 50
	await wait_process_frames(2)
	assert_eq(_shown_fades().size(), 2)
