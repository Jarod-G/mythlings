class_name SideScroll
extends ScrollContainer
## A line scrolled sideways by dragging, with a finger or the mouse, or with the wheel. The bar is
## hidden: a fade on an edge says there is more that way. A drag cancels the press of the button it
## started on, so its buttons must let events through (MOUSE_FILTER_PASS).

## A shorter move is a tap.
const DEADZONE := 8.0
const WHEEL_STEP := 48

var _pressed := false
var _dragging := false
var _from_x := 0.0
var _from_scroll := 0


func _init() -> void:
	vertical_scroll_mode = SCROLL_MODE_DISABLED
	horizontal_scroll_mode = SCROLL_MODE_SHOW_NEVER
	# The engine's own fades, on the sides that hide something.
	scroll_hint_mode = SCROLL_HINT_MODE_ALL


## Accepting an event keeps the built-in touch scrolling from moving the line a second time.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_pressed = true
			_dragging = false
			_from_x = button.global_position.x
			_from_scroll = scroll_horizontal
		else:
			_pressed = false
			_dragging = false
		accept_event()
	elif button and button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP,
			MOUSE_BUTTON_WHEEL_DOWN] and (has_more(-1) or has_more(1)):
		scroll_horizontal += WHEEL_STEP if button.button_index == MOUSE_BUTTON_WHEEL_DOWN \
				else -WHEEL_STEP
		accept_event()
	elif motion and _pressed:
		var moved := motion.global_position.x - _from_x
		if not _dragging and absf(moved) > DEADZONE:
			_dragging = true
			propagate_notification(NOTIFICATION_SCROLL_BEGIN)
		if _dragging:
			scroll_horizontal = _from_scroll - roundi(moved)
		accept_event()


## True when content is hidden toward `side` (-1 left, 1 right).
func has_more(side: int) -> bool:
	var bar := get_h_scroll_bar()
	if side < 0:
		return bar.value > bar.min_value
	return bar.value + bar.page < bar.max_value

