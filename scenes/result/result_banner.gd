class_name ResultBanner
extends Control
## The ribbon of the result screen (E10-17): the outcome on an amber ribbon with a pulsing glow for
## a victory, on a dull one otherwise. It pops in each time it is shown. Display only.

const HEIGHT := 72.0
## The ribbon itself, inside the control.
const BAND_TOP := 12.0
const BAND_HEIGHT := 48.0
## How far the tails stick out of the band, and how deep their notch is.
const TAIL := 28.0
const NOTCH := 12.0
const POP_SECONDS := 0.3

## Room left free on each side of the ribbon.
var inset := 0.0:
	set(value):
		inset = value
		queue_redraw()

var _label := Label.new()
var _victory := false
var _time := 0.0


func _init() -> void:
	custom_minimum_size.y = HEIGHT
	mouse_filter = MOUSE_FILTER_IGNORE
	_label.theme_type_variation = &"TitleLabel"
	_label.add_theme_constant_override("outline_size", 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.set_anchors_preset(PRESET_TOP_WIDE)
	_label.offset_top = BAND_TOP
	_label.offset_bottom = BAND_TOP + BAND_HEIGHT
	add_child(_label)
	set_process(false)


func show_outcome(text: String, victory: bool) -> void:
	_victory = victory
	_label.text = text
	_label.add_theme_color_override("font_color",
			UiPalette.PRIMARY_TEXT if victory else UiPalette.TEXT)
	set_process(victory)
	queue_redraw()


func get_text() -> String:
	return _label.text


func is_victory() -> bool:
	return _victory


## The ribbon grows into place.
func pop() -> void:
	if not is_inside_tree():
		return
	pivot_offset = size / 2.0
	scale = Vector2(0.6, 0.6)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
			.tween_property(self, "scale", Vector2.ONE, POP_SECONDS)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x / 2.0, BAND_TOP + BAND_HEIGHT / 2.0)
	if _victory:
		var pulse := 1.0 + 0.06 * sin(_time * 3.0)
		for i in 3:
			draw_set_transform(center, 0.0, Vector2(2.6, 1.0) * pulse)
			draw_circle(Vector2.ZERO, 56.0 - i * 12.0, Color(UiPalette.GOLD, 0.08))
		draw_set_transform(Vector2.ZERO)
	var fill := UiPalette.PRIMARY if _victory else UiPalette.MUTED
	var top := BAND_TOP + 12.0
	var bottom := BAND_TOP + BAND_HEIGHT + 8.0
	for side: float in [-1.0, 1.0]:
		var inner := center.x + side * (size.x / 2.0 - inset - TAIL - 4.0)
		var outer := center.x + side * (size.x / 2.0 - inset)
		draw_colored_polygon(PackedVector2Array([Vector2(inner, top), Vector2(outer, top),
				Vector2(outer - side * NOTCH, (top + bottom) / 2.0), Vector2(outer, bottom),
				Vector2(inner, bottom)]), fill.darkened(0.35))
	var band := Rect2(TAIL + inset, BAND_TOP, size.x - 2.0 * (TAIL + inset), BAND_HEIGHT)
	draw_rect(band.grow(2.0), UiPalette.OUTLINE)
	draw_rect(band, fill)
	draw_rect(Rect2(band.position + Vector2(0, 4), Vector2(band.size.x, 2)), fill.lightened(0.35))
	draw_rect(Rect2(band.position.x, band.end.y - 6.0, band.size.x, 6.0), fill.darkened(0.2))
