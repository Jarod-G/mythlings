class_name LongPressButton
extends Button
## A button whose detail shows when it is held (GDD §8: details on long press). A hold emits
## `long_pressed` and no `tapped`; a short press emits `tapped`. While held it fills from left to
## right (E10-19), so that the player sees the hold counting: amber on a dark button, dark brown
## on a light one, under a light outlined label (E10-27). Display only.

signal tapped
signal long_pressed
## A list started to scroll under the finger: the press is dropped, with no `button_up`.
signal cancelled

const LONG_PRESS_SECONDS := 0.4
## Share of the fill lost per second once released.
const DRAIN_PER_SECOND := 6.0
const FLASH_SECONDS := 0.2
## The two fills; each button takes the one standing out more from its own color.
const FILLS: Array[Color] = [UiPalette.PRIMARY, UiPalette.OUTLINE]
## The boxes a held button can show.
const BOXES: Array[String] = ["normal", "hover", "pressed", "hover_pressed"]
## The label colors overridden while it fills, to stay readable on both parts.
const TEXT_STATES: Array[String] = ["font_color", "font_hover_color", "font_pressed_color",
		"font_hover_pressed_color"]
const TEXT_OUTLINE := 4
const FLASH := Color(1, 1, 1, 0.5)

var _timer := Timer.new()
var _held := false  # the current press already was a long press
var _fill := 0.0
var _flash := 0.0  # seconds left
var _box := StyleBoxFlat.new()
var _hold_box: HoldFillBox  # the style while filling, else null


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


func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN:
		_timer.stop()
		cancelled.emit()


## The share of the button filled by the current hold, 0 to 1.
func get_fill_ratio() -> float:
	return _fill


func is_flashing() -> bool:
	return _flash > 0.0


## The fill of a button of color `button_color`.
static func fill_for(button_color: Color) -> Color:
	return FILLS[0] if contrast(FILLS[0], button_color) > contrast(FILLS[1], button_color) \
			else FILLS[1]


## The colour of a button's face, whether its box is flat or a picture of the kit.
static func face_of(box: StyleBox) -> Color:
	var flat_box := box as StyleBoxFlat
	return flat_box.bg_color if flat_box else box.get_meta(&"face", UiPalette.BACKGROUND)


## The WCAG contrast ratio of two opaque colors, 1 to 21.
static func contrast(a: Color, b: Color) -> float:
	var first := a.srgb_to_linear().get_luminance()
	var second := b.srgb_to_linear().get_luminance()
	return (maxf(first, second) + 0.05) / (minf(first, second) + 0.05)


func _process(delta: float) -> void:
	if _timer.is_stopped():
		_fill = move_toward(_fill, 0.0, DRAIN_PER_SECOND * delta)
	else:
		_fill = 1.0 - _timer.time_left / LONG_PRESS_SECONDS
	_flash = maxf(_flash - delta, 0.0)
	_update_fill()
	if _timer.is_stopped() and _fill == 0.0 and _flash == 0.0:
		set_process(false)
	queue_redraw()


## Only the end flash is drawn over the button; the fill is part of its style.
func _draw() -> void:
	if _flash == 0.0:
		return
	var shape := get_theme_stylebox("pressed") as StyleBoxFlat
	_box.set_corner_radius_all(shape.corner_radius_top_left if shape else 0)
	_box.bg_color = Color(FLASH, FLASH.a * _flash / FLASH_SECONDS)
	draw_style_box(_box, Rect2(Vector2.ZERO, size))


func _start_fill() -> void:
	_end_fill()
	var box := get_theme_stylebox("pressed")
	var color := face_of(box)
	# A see-through button shows the screen behind it.
	_hold_box = HoldFillBox.new(box, fill_for(UiPalette.BACKGROUND.blend(color)))
	for state in BOXES:
		add_theme_stylebox_override(state, _hold_box)
	for state in TEXT_STATES:
		add_theme_color_override(state, UiPalette.TEXT)
	add_theme_color_override("font_outline_color", UiPalette.OUTLINE)
	add_theme_constant_override("outline_size", TEXT_OUTLINE)


func _update_fill() -> void:
	if _hold_box == null:
		return
	if _fill == 0.0 and _timer.is_stopped():
		_end_fill()
	else:
		_hold_box.share = _fill


func _end_fill() -> void:
	if _hold_box == null:
		return
	_hold_box = null
	for state in BOXES:
		remove_theme_stylebox_override(state)
	for state in TEXT_STATES + ["font_outline_color"]:
		remove_theme_color_override(state)
	remove_theme_constant_override("outline_size")


func _on_down() -> void:
	_held = false
	if is_inside_tree():
		_fill = 0.0
		_flash = 0.0
		_start_fill()
		_timer.start()
		set_process(true)


func _on_held() -> void:
	_held = true
	_fill = 0.0
	_flash = FLASH_SECONDS
	_end_fill()
	queue_redraw()
	long_pressed.emit()


func _on_pressed() -> void:
	_timer.stop()
	if not _held:
		tapped.emit()
	_held = false
