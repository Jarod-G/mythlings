class_name AutoBadge
extends HBoxContainer
## The "Auto" badge of a fight (#1013), under the speed button: off it is dark and dim, on it is
## honey with a light glow, its loop arrow turns (still with reduced motion) and the number of the
## run shows beside it. Beside it, once, what it does. Display only: the run is `AutoFarm`'s.

signal toggled(on: bool)

const DEFAULT_PATH := "user://auto_badge.cfg"
const SIDE := 48.0
## Room of the word under the arrow.
const NAME_HEIGHT := 14.0
## Turns a second.
const TURN_SPEED := 0.25
const DIM := Color(1, 1, 1, 0.45)
const GLOW := Color(0.91, 0.64, 0.24, 0.45)

## Where the "already explained" mark is kept: a device setting (tests point it elsewhere).
static var path := DEFAULT_PATH

var _button := Button.new()
var _arrow := TextureRect.new()
var _name := Label.new()
var _plate := PanelContainer.new()
var _text := Label.new()
var _on := false
var _run := 0
var _limit := 0
var _hint := false


func _init() -> void:
	add_theme_constant_override(&"separation", 8)
	_button.custom_minimum_size = Vector2(SIDE, SIDE)
	_button.pressed.connect(func() -> void:
		_hint = false
		show_run(not _on, _run, _limit)
		toggled.emit(_on))
	add_child(_button)
	_arrow.texture = UiIcons.texture("mode_auto", 24)
	_arrow.mouse_filter = MOUSE_FILTER_IGNORE
	_arrow.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_arrow.set_anchors_preset(PRESET_FULL_RECT)
	_arrow.offset_bottom = -NAME_HEIGHT
	_arrow.resized.connect(func() -> void: _arrow.pivot_offset = _arrow.size / 2.0)
	_button.add_child(_arrow)
	_name.mouse_filter = MOUSE_FILTER_IGNORE
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_font_size_override(&"font_size", 12)
	_name.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_name.grow_vertical = GROW_DIRECTION_BEGIN
	_button.add_child(_name)
	var dark := StyleBoxFlat.new()
	dark.bg_color = Color(UiPalette.OUTLINE, 0.85)
	dark.set_corner_radius_all(4)
	dark.set_content_margin_all(6)
	_plate.add_theme_stylebox_override(&"panel", dark)
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	_plate.size_flags_vertical = SIZE_SHRINK_CENTER
	_plate.add_child(_text)
	_text.theme_type_variation = &"SmallLabel"
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_plate)
	_refresh()


func _ready() -> void:
	_button.tooltip_text = tr("ui.auto.toggle")
	_name.text = tr("ui.auto.toggle")
	_refresh()


## Shows the badge for a fight; `explain` writes what it does, the first time only.
func open(on: bool, run: int, limit: int, explain: bool) -> void:
	show()
	_hint = explain and _first_time()
	show_run(on, run, limit)


func show_run(on: bool, run: int, limit: int) -> void:
	_on = on
	_run = run
	_limit = limit
	_refresh()


func is_on() -> bool:
	return _on


func get_button() -> Button:
	return _button


func get_text() -> String:
	return _text.text


func _process(delta: float) -> void:
	if _on and not Motion.is_reduced():
		_arrow.rotation = fmod(_arrow.rotation + delta * TAU * TURN_SPEED, TAU)
	else:
		_arrow.rotation = 0.0


func _refresh() -> void:
	_button.theme_type_variation = &"PrimaryButton" if _on else &""
	_arrow.modulate = Color.WHITE if _on else DIM
	queue_redraw()
	if _hint:
		_text.text = tr("ui.auto.hint")
	else:
		_text.text = tr("ui.auto.count") % [_run, _limit] if _on and _run > 0 else ""
	_plate.visible = _text.text != ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW and _on:
		draw_rect(_button.get_rect().grow(3.0), GLOW)


static func _first_time() -> bool:
	var file := ConfigFile.new()
	file.load(path)
	if file.get_value("auto", "explained", false):
		return false
	file.set_value("auto", "explained", true)
	file.save(path)
	return true
