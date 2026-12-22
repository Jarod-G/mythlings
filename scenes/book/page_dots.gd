class_name PageDots
extends Control
## One dot a page, the current one longer and amber (#774). Display only.

const DOT := 8.0
const LONG := 20.0
const GAP := 8.0

var _count := 0
var _current := 0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_horizontal = SIZE_EXPAND_FILL
	custom_minimum_size.y = DOT


func show_page(current: int, count: int) -> void:
	_current = current
	_count = count
	queue_redraw()


func _draw() -> void:
	if _count < 2:
		return
	var gap := minf(GAP, maxf((size.x - LONG - DOT * (_count - 1)) / (_count - 1), 2.0))
	var x := (size.x - LONG - (DOT + gap) * (_count - 1)) / 2.0
	for i in _count:
		var wide := LONG if i == _current else DOT
		var box := StyleBoxFlat.new()
		box.bg_color = UiPalette.PRIMARY if i == _current else UiPalette.MUTED
		box.set_corner_radius_all(int(DOT / 2.0))
		draw_style_box(box, Rect2(x, (size.y - DOT) / 2.0, wide, DOT))
		x += wide + gap
