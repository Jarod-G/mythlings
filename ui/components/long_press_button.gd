class_name LongPressButton
extends Button
## A button whose detail shows when it is held (GDD §8: details on long press). A hold emits
## `long_pressed` and no `tapped`; a short press emits `tapped`. Display only.

signal tapped
signal long_pressed

const LONG_PRESS_SECONDS := 0.4

var _timer := Timer.new()
var _held := false  # the current press already was a long press


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	_timer.one_shot = true
	_timer.wait_time = LONG_PRESS_SECONDS
	_timer.timeout.connect(_on_held)
	add_child(_timer)
	button_down.connect(_on_down)
	button_up.connect(_timer.stop)
	pressed.connect(_on_pressed)


func _on_down() -> void:
	_held = false
	if is_inside_tree():
		_timer.start()


func _on_held() -> void:
	_held = true
	long_pressed.emit()


func _on_pressed() -> void:
	_timer.stop()
	if not _held:
		tapped.emit()
	_held = false
