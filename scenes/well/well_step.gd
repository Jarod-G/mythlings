class_name WellStep
extends Control
## One floor of the Well's path: a node on the continuous vertical line (a diamond for a Guardian)
## and its text. Display only.

enum Progress { CLEARED, CURRENT, COMING }

const HEIGHT := 72
const LINE_X := 24.0
const TEXT_X := 48
const RADIUS := 8.0
const GUARDIAN_RADIUS := 14.0

var _progress := Progress.COMING
var _guardian := false
var _first := false
var _last := false
var _label := CostLabel.new()


func _init() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	# Lets a finger drag scroll the path.
	mouse_filter = Control.MOUSE_FILTER_PASS
	_label.centered = false
	_label.add_theme_font_size_override(&"normal_font_size", 14)
	_label.add_theme_constant_override("line_separation", 0)
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.offset_left = TEXT_X
	add_child(_label)
	resized.connect(_centre_text)


## `ends` is [is the first floor, is the last one], where the line stops.
func show_floor(text: String, progress: Progress, guardian: bool, ends: Array[bool]) -> void:
	_label.show_cost(text)
	_centre_text.call_deferred()
	_progress = progress
	_guardian = guardian
	_first = ends[0]
	_last = ends[1]
	var color := UiPalette.TEXT_DIM if progress == Progress.COMING else UiPalette.TEXT
	_label.add_theme_color_override("default_color", color)
	queue_redraw()


func get_text() -> String:
	return _label.get_plain()


## The text is as high as its lines, in the middle of the floor.
func _centre_text() -> void:
	var top := maxf(0.0, (size.y - _label.get_content_height()) / 2.0)
	_label.offset_top = top
	_label.offset_bottom = 0.0


func _draw() -> void:
	if _progress == Progress.CURRENT:
		draw_rect(Rect2(Vector2.ZERO, size), UiPalette.PANEL_LIGHT)
	var center := Vector2(LINE_X, size.y / 2.0)
	draw_line(Vector2(LINE_X, center.y if _first else 0.0),
			Vector2(LINE_X, center.y if _last else size.y), UiPalette.MUTED, 4.0)
	var color: Color = [UiPalette.TEXT, UiPalette.GOLD, UiPalette.MUTED][_progress]
	if _guardian:
		var r := GUARDIAN_RADIUS
		draw_colored_polygon(PackedVector2Array([center + Vector2(0, -r), center + Vector2(r, 0),
				center + Vector2(0, r), center + Vector2(-r, 0)]), color)
	else:
		draw_circle(center, RADIUS, color)
