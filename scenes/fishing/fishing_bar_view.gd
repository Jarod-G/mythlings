class_name FishingBarView
extends Control
## The bar of a fight (#994): the honey zone, the fish marker and, beside it, the catch gauge, told by
## its height and its percentage. Display only: the core `FishingBar` moves.

const WIDTH := 60.0
const TUBE := 32.0
const GAUGE_X := 40.0
const GAUGE_WIDTH := 16.0
const TEXT_ROOM := 20.0
const HONEY := Color("ffd98a")
const FILL := Color("ffd84d")

var _bar: FishingBar


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hide()


func show_bar(bar: FishingBar) -> void:
	_bar = bar
	show()
	queue_redraw()


func get_bar() -> FishingBar:
	return _bar


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if _bar == null:
		return
	var height := size.y - TEXT_ROOM
	var tube := Rect2(0, 0, TUBE, height)
	draw_rect(tube.grow(3.0), UiPalette.OUTLINE)
	draw_rect(tube, UiPalette.PANEL)
	var zone := _bar.zone_size() * height
	var top := height - (_bar.zone_center() * height + zone / 2.0)
	draw_rect(Rect2(0, top, TUBE, zone), HONEY if _bar.in_zone() else Color(HONEY, 0.65))
	draw_rect(Rect2(0, top, TUBE, zone), Color.WHITE, false, 2.0 if _bar.in_zone() else 1.0)
	# The marker: a small fish, kept inside the tube.
	var fish := Vector2(FishArt.SIZE) * 2.0
	var at := clampf(height - _bar.marker() * height, fish.y / 2.0, height - fish.y / 2.0)
	draw_texture_rect(FishArt.texture("reed_gudgeon"), Rect2(Vector2(TUBE / 2.0 - fish.x / 2.0, at - fish.y / 2.0),
			fish), false)
	var gauge := Rect2(GAUGE_X, 0, GAUGE_WIDTH, height)
	draw_rect(gauge.grow(3.0), UiPalette.OUTLINE)
	draw_rect(gauge, UiPalette.PANEL)
	var filled := _bar.gauge() * height
	draw_rect(Rect2(GAUGE_X, height - filled, GAUGE_WIDTH, filled), FILL)
	for i in range(1, 4):
		draw_rect(Rect2(GAUGE_X, height * i / 4.0, GAUGE_WIDTH, 1), UiPalette.OUTLINE)
	var font := get_theme_default_font()
	var text := "%d %%" % roundi(_bar.gauge() * 100.0)
	var at_text := Vector2(GAUGE_X + GAUGE_WIDTH / 2.0 - 24.0, size.y)
	draw_string_outline(font, at_text, text, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 13, 5, UiPalette.OUTLINE)
	draw_string(font, at_text, text, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 13, UiPalette.TEXT)
