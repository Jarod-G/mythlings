class_name DuoThread
extends Control
## The thin golden thread of a duo (#800): a slack wavy line between two points, drawn between the
## two monsters of a card (`Control` use) or by the fight (`draw_thread`). Display only.

const GOLD := Color("f2cf7a")
const WIDTH := 2.0
const GLOW_WIDTH := 6.0
const WAVE := 6.0
const POINTS := 24


## The thread from `from` to `to` on `canvas`, its first `share` only (0 to 1).
static func draw_thread(canvas: CanvasItem, from: Vector2, to: Vector2, alpha := 1.0,
		share := 1.0) -> void:
	var side := (to - from).orthogonal().normalized()
	var points := PackedVector2Array()
	for i in POINTS + 1:
		var t := clampf(share, 0.0, 1.0) * i / POINTS
		points.append(from.lerp(to, t) + side * sin(t * TAU) * WAVE)
	if share <= 0.0 or alpha <= 0.0 or from.is_equal_approx(to):
		return
	canvas.draw_polyline(points, Color(GOLD, 0.3 * alpha), GLOW_WIDTH)
	canvas.draw_polyline(points, Color(GOLD, alpha), WIDTH)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_thread(self, Vector2(0, size.y / 2.0), Vector2(size.x, size.y / 2.0))
