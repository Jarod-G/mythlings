class_name Fireflies
extends Control
## A few fireflies drifting around given points; they hold still with reduced motion.

const DRIFT := 10.0

var _points: Array[Vector2] = []
var _time := 0.0


func _init(points: Array[Vector2] = []) -> void:
	_points = points
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not is_visible_in_tree() or Motion.is_reduced():
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	for i in _points.size():
		var at := _points[i] + Vector2(sin(_time * 0.7 + i), cos(_time * 0.9 + i * 2.0)) * DRIFT
		var glow := 0.55 + 0.45 * sin(_time * 1.8 + i * 1.7)
		draw_circle(at, 4.0, Color(UiPalette.GLOW, 0.18 * glow))
		draw_rect(Rect2(at - Vector2.ONE, Vector2.ONE * 2.0), Color(UiPalette.GLOW, glow))
