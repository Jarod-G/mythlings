class_name FishingGauge
extends Control
## The gauge of the fishing game (E17-8): a bar from 0 to 1000 with the common, good and perfect
## zones around the target, and a marker that follows the held line. Static apart from the marker,
## so it reads the same with reduced motion. Display only.

const HEIGHT := 44.0
const BACK := Color("1c2a3a")
const COMMON := Color("3d5a80")
const GOOD := Color("6f9a5b")
const PERFECT := Color("f3d08a")
const MARKER := Color("f6ead2")

var _zones := {}
var _marker := 0


func _init() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	mouse_filter = MOUSE_FILTER_IGNORE


## `gauge` is a `Fishing.gauge`: {target, perfect_half, good_half, common_half}; {} hides the zones.
func set_zones(gauge: Dictionary) -> void:
	_zones = gauge
	queue_redraw()


## The marker, per mille.
func set_marker(position: int) -> void:
	_marker = clampi(position, 0, Fishing.GAUGE_MAX)
	queue_redraw()


func get_marker() -> int:
	return _marker


func get_zones() -> Dictionary:
	return _zones


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	if not _zones.is_empty():
		for pair: Array in [["common_half", COMMON], ["good_half", GOOD], ["perfect_half", PERFECT]]:
			var left := _x(_zones["target"] - _zones[pair[0]])
			var right := _x(_zones["target"] + _zones[pair[0]])
			draw_rect(Rect2(left, 4.0, right - left, size.y - 8.0), pair[1])
	var at := _x(_marker)
	draw_rect(Rect2(at - 2.0, 0.0, 4.0, size.y), MARKER)
	draw_colored_polygon(PackedVector2Array([Vector2(at - 6.0, 0.0), Vector2(at + 6.0, 0.0),
			Vector2(at, 8.0)]), MARKER)


func _x(position: int) -> float:
	return clampf(position, 0, Fishing.GAUGE_MAX) / float(Fishing.GAUGE_MAX) * size.x
