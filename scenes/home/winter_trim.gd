class_name WinterTrim
extends Control
## The small Christmas touches on Home's interface (E10-70): a ribbon bow on the chest, holly on a
## corner of "Play", a snow trim under the top bar. Display only.

enum Kind { BOW, HOLLY, SNOW }

const RED := Color("a22633")
const BERRY := Color("e43b44")
const HOLLY_LEAF := Color("3e8948")
const SNOW := Color("e8f0ff")

var _kind: Kind


func _init(kind: Kind) -> void:
	_kind = kind
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	match _kind:
		Kind.BOW:
			var knot := Vector2(size.x / 2.0, 0)
			for side: float in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([knot, knot + Vector2(11 * side, -7),
						knot + Vector2(12 * side, 3)]), BERRY)
				draw_line(knot, knot + Vector2(6 * side, 10), RED, 3.0)
			draw_rect(Rect2(knot - Vector2(3, 3), Vector2(6, 6)), RED)
		Kind.HOLLY:
			for way: Vector2 in [Vector2(14, -3), Vector2(-3, 13), Vector2(-11, -8)]:
				var side := way.orthogonal() * 0.35
				draw_colored_polygon(PackedVector2Array([Vector2.ZERO, way * 0.5 + side, way,
						way * 0.5 - side]), HOLLY_LEAF)
			for berry: Vector2 in [Vector2(-2, 0), Vector2(3, -1), Vector2(1, 4)]:
				draw_circle(berry, 2.5, BERRY)
		Kind.SNOW:
			draw_rect(Rect2(0, 0, size.x, 2), SNOW)
			var x := 6.0
			var i := 0
			while x < size.x:
				draw_circle(Vector2(x, 1), 3.0 + (i * 5 % 4), SNOW)
				x += 11.0 + (i * 7 % 5)
				i += 1
