class_name LongPressButton
extends Button
## A button whose detail shows when it is held (GDD §8: details on long press). A hold emits
## `long_pressed` and no `tapped`; a short press emits `tapped`. While held it fills from left to
## right (E10-19), so that the player sees the hold counting. Display only.

signal tapped
signal long_pressed

const LONG_PRESS_SECONDS := 0.4
## Share of the fill lost per second once released.
const DRAIN_PER_SECOND := 6.0
const FLASH_SECONDS := 0.2
## Over the button's own colour, so that the filled part is a lighter shade of it.
const FILL := Color(1, 1, 1, 0.18)
const FLASH := Color(1, 1, 1, 0.5)

var _timer := Timer.new()
var _held := false  # the current press already was a long press
var _fill := 0.0
var _flash := 0.0  # seconds left
var _box := StyleBoxFlat.new()


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	_timer.one_shot = true
	_timer.wait_time = LONG_PRESS_SECONDS
	_timer.timeout.connect(_on_held)
	add_child(_timer)
	button_down.connect(_on_down)
	button_up.connect(_timer.stop)
	pressed.connect(_on_pressed)


func _ready() -> void:
	set_process(false)


## The share of the button filled by the current hold, 0 to 1.
func get_fill_ratio() -> float:
	return _fill


func is_flashing() -> bool:
	return _flash > 0.0


func _process(delta: float) -> void:
	if _timer.is_stopped():
		_fill = move_toward(_fill, 0.0, DRAIN_PER_SECOND * delta)
	else:
		_fill = 1.0 - _timer.time_left / LONG_PRESS_SECONDS
	_flash = maxf(_flash - delta, 0.0)
	if _timer.is_stopped() and _fill == 0.0 and _flash == 0.0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if _flash == 0.0 and _fill == 0.0:
		return
	var shape := get_theme_stylebox("pressed") as StyleBoxFlat
	var radius := shape.corner_radius_top_left if shape else 0
	_box.set_corner_radius_all(radius)
	var share := 1.0 if _flash > 0.0 else _fill
	if share < 1.0:
		# A straight front while filling.
		_box.corner_radius_top_right = 0
		_box.corner_radius_bottom_right = 0
	_box.bg_color = Color(FLASH, FLASH.a * _flash / FLASH_SECONDS) if _flash > 0.0 else FILL
	draw_style_box(_box, Rect2(0, 0, size.x * share, size.y))


func _on_down() -> void:
	_held = false
	if is_inside_tree():
		_fill = 0.0
		_flash = 0.0
		_timer.start()
		set_process(true)


func _on_held() -> void:
	_held = true
	_fill = 0.0
	_flash = FLASH_SECONDS
	queue_redraw()
	long_pressed.emit()


func _on_pressed() -> void:
	_timer.stop()
	if not _held:
		tapped.emit()
	_held = false
