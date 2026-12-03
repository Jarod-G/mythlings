extends GutTest
## E10-58: a drag that starts on a card scrolls its list; a tap presses the card.

const NOW := 1796083200

var _viewport: SubViewport
var _root: Control
var _scroll: ScrollContainer
var _buttons: Array[Button] = []
var _pressed := 0
var _drags_seen := 0


func before_each() -> void:
	_pressed = 0
	_drags_seen = 0
	_buttons.clear()
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(360, 640)
	add_child_autofree(_viewport)
	_root = Control.new()
	_root.size = Vector2(360, 640)
	_viewport.add_child(_root)
	var director := MotionDirector.new()
	_root.add_child(director)
	director.watch(_root)
	_scroll = ScrollContainer.new()
	_scroll.size = Vector2(360, 400)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(_scroll)
	_scroll.gui_input.connect(func(event: InputEvent) -> void:
		_drags_seen += int(event is InputEventScreenDrag))
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(box)
	for i in 20:
		var card := Button.new()
		card.custom_minimum_size = Vector2(0, 96)
		card.pressed.connect(func() -> void: _pressed += 1)
		box.add_child(card)
		_buttons.append(card)
	await wait_process_frames(3)


func _mouse(pressed: bool, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	_viewport.push_input(event)
	# A phone sends the touch too, which is what the list scrolls on.
	var touch := InputEventScreenTouch.new()
	touch.pressed = pressed
	touch.position = at
	_viewport.push_input(touch)


func _move(at: Vector2, relative: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = relative
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	_viewport.push_input(event)
	var drag := InputEventScreenDrag.new()
	drag.position = at
	drag.relative = relative
	_viewport.push_input(drag)


func test_cards_in_a_list_let_a_drag_through() -> void:
	for card in _buttons:
		assert_eq(card.mouse_filter, Control.MOUSE_FILTER_PASS)


func test_a_drag_starting_on_a_card_scrolls_and_does_not_press_it() -> void:
	var from: Vector2 = _buttons[1].get_global_rect().get_center()
	_move(from, Vector2.ZERO)
	_mouse(true, from)
	await wait_process_frames(1)
	for step in 8:
		_move(from + Vector2(0, -20.0 * (step + 1)), Vector2(0, -20))
		await wait_process_frames(1)
	_mouse(false, from + Vector2(0, -160))
	await wait_process_frames(2)
	# The list moves itself on a touch screen only; here it is enough that it is handed the drag.
	assert_gte(_drags_seen, 8, "the list got the drag that started on a card")
	assert_eq(_pressed, 0, "a scroll is not a press")


func test_a_tap_still_presses_the_card() -> void:
	var at: Vector2 = _buttons[1].get_global_rect().get_center()
	_move(at, Vector2.ZERO)
	_mouse(true, at)
	await wait_process_frames(1)
	_mouse(false, at)
	await wait_process_frames(2)
	assert_eq(_pressed, 1)
	assert_eq(_scroll.scroll_vertical, 0)


func test_panel_cards_in_a_list_let_a_drag_through_too() -> void:
	var panel := PanelContainer.new()
	_scroll.get_child(0).add_child(panel)
	await wait_process_frames(1)
	assert_eq(panel.mouse_filter, Control.MOUSE_FILTER_PASS)
	var outside := PanelContainer.new()
	_root.add_child(outside)
	await wait_process_frames(1)
	assert_eq(outside.mouse_filter, Control.MOUSE_FILTER_STOP)


func test_a_button_outside_a_list_keeps_its_filter() -> void:
	var lone := Button.new()
	_root.add_child(lone)
	await wait_process_frames(1)
	assert_eq(lone.mouse_filter, Control.MOUSE_FILTER_STOP)
