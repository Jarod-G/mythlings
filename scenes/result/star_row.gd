class_name StarRow
extends Control
## The three stars of a campaign win (E10-17), the earned ones popping in one by one. Display only.

const STARS := 3
const RADIUS := 18.0
const MIN_RADIUS := 1.0
const SPACING := 52.0

## Stars earned.
var earned := 0
## Share of the reveal done, 0 to 1.
var progress := 1.0:
	set(value):
		progress = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(SPACING * STARS, RADIUS * 2.0 + 8.0)


func _draw() -> void:
	for i in STARS:
		var center := Vector2(size.x / 2.0 + (i - 1) * SPACING, size.y / 2.0)
		_star(center, RADIUS, UiPalette.MUTED.darkened(0.3))
		# Each earned star takes its own part of the reveal.
		var share := clampf(progress * earned - i, 0.0, 1.0)
		if i < earned and share > 0.0:
			# Overshoots, then settles.
			_star(center, RADIUS * (share + 0.35 * sin(share * PI)), UiPalette.GOLD)


func _star(center: Vector2, radius: float, color: Color) -> void:
	# A polygon this small cannot be triangulated.
	if radius < MIN_RADIUS:
		return
	var points := PackedVector2Array()
	for i in 10:
		var angle := -PI / 2.0 + PI * i / 5.0
		points.append(center + Vector2.from_angle(angle) * radius * (1.0 if i % 2 == 0 else 0.5))
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, UiPalette.OUTLINE, 2.0)
