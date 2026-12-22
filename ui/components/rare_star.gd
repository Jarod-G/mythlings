class_name RareStar
extends Control
## A small gold star with a dark edge: this monster wears its rare colours (E4, #736). Drawn, so
## that it never relies on the colour of the monster. Display only.

const SIDE := 14.0
const POINTS := 5
const INNER := 0.45


func _init() -> void:
	custom_minimum_size = Vector2(SIDE, SIDE)
	size = custom_minimum_size
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var corners := PackedVector2Array()
	for i in POINTS * 2:
		var reach := SIDE / 2.0 * (1.0 if i % 2 == 0 else INNER)
		corners.append(size / 2.0 + Vector2.from_angle(-PI / 2.0 + PI * i / POINTS) * reach)
	draw_colored_polygon(corners, UiPalette.GOLD)
	corners.append(corners[0])
	draw_polyline(corners, UiPalette.OUTLINE, 1.0)
