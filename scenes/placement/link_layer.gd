class_name LinkLayer
extends Control
## The threads between two monsters of a hidden link, over the placement cells (#874): gold with
## the chain emblem side by side (a tap on it asks for its name, #800), dotted with "?" apart.
## Display only.

signal link_tapped(id: String)


const GOLD := Color("f2cf7a")
const HINT := Color("f4ecd0", 0.8)
const BOX := Color(0.08, 0.06, 0.05, 0.9)
## Height of a thread above the feet of its monsters.
const LIFT := 30.0
## The hint arcs over the monsters in between.
const ARC := 36.0
const DASH := 6.0
## The touch target on the emblem.
const TAP := Vector2(48, 48)

var _threads: Array = []  # {from, to (Controls), hint, id (side by side only)}
var _taps := {}  # link id -> Button


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func set_threads(threads: Array) -> void:
	_threads = threads
	_build_taps()
	queue_redraw()
	# The cells move at the next layout pass.
	queue_redraw.call_deferred()


func get_threads() -> Array:
	return _threads


func get_tap(id: String) -> Button:
	return _taps.get(id)


## A tap target of its own leaves a drag over it to the cells.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN or what == NOTIFICATION_DRAG_END:
		for tap: Button in _taps.values():
			tap.mouse_filter = MOUSE_FILTER_IGNORE if what == NOTIFICATION_DRAG_BEGIN \
					else MOUSE_FILTER_STOP


func _build_taps() -> void:
	for tap: Button in _taps.values():
		remove_child(tap)
		tap.queue_free()
	_taps.clear()
	for thread: Dictionary in _threads:
		if thread.get("id", "") == "":
			continue
		var tap := Button.new()
		tap.flat = true
		tap.focus_mode = FOCUS_NONE
		for state: String in ["normal", "hover", "pressed"]:
			tap.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		tap.size = TAP
		tap.tooltip_text = tr("link.%s.name" % thread["id"])
		var id: String = thread["id"]
		tap.pressed.connect(func() -> void: link_tapped.emit(id))
		add_child(tap)
		_taps[id] = tap


func _place_taps() -> void:
	for thread: Dictionary in _threads:
		var tap: Button = _taps.get(thread.get("id", ""))
		if tap:
			tap.position = (_anchor(thread["from"]) + _anchor(thread["to"])) / 2.0 - TAP / 2.0


func _draw() -> void:
	_place_taps()
	for thread: Dictionary in _threads:
		var from := _anchor(thread["from"])
		var to := _anchor(thread["to"])
		var middle := (from + to) / 2.0
		if thread["hint"]:
			var control := middle + Vector2(0, -ARC * 2.0)
			var points := PackedVector2Array()
			for i in 25:
				var t := i / 24.0
				points.append(from.lerp(control, t).lerp(control.lerp(to, t), t))
			for i in range(0, 24, 2):
				draw_line(points[i], points[i + 1], HINT, 2.0)
			_box(points[12], 36.0)
			var font := get_theme_default_font()
			draw_string(font, points[12] + Vector2(-18, 6), "?", HORIZONTAL_ALIGNMENT_CENTER, 36, 16, HINT)
		else:
			draw_line(from, to, Color(GOLD, 0.35), 6.0)
			draw_line(from, to, GOLD, 2.0)
			_box(middle, 40.0)
			# Two rings holding each other.
			for side: float in [-6.0, 6.0]:
				draw_arc(middle + Vector2(side, 0), 8.0, 0.0, TAU, 20, GOLD, 3.0)


func _box(at: Vector2, width: float) -> void:
	var rect := Rect2(at - Vector2(width / 2.0, 12), Vector2(width, 24))
	draw_rect(rect, BOX)
	draw_rect(rect, GOLD, false, 2.0)


func _anchor(cell: Control) -> Vector2:
	var rect := cell.get_global_rect()
	return Vector2(rect.get_center().x, rect.end.y - PlacementSlot.LEVEL_ROW - LIFT) - global_position
