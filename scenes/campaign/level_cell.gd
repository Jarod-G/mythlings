class_name LevelCell
extends Button
## One level of the campaign map: its number, then its stars (drawn, the font has no star glyph)
## or a padlock while it is closed. Display only.

const SIZE := Vector2(76, 64)
const STAR_RADIUS := 6.0
const STAR_GAP := 16.0

var stars := 0


func _init() -> void:
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_NONE


func show_level(number: int, won_stars: int, unlocked: bool) -> void:
	# The empty second line leaves room for the drawing.
	text = "%d\n " % number
	stars = won_stars
	disabled = not unlocked
	queue_redraw()


func _draw() -> void:
	var center := Vector2(size.x / 2.0, size.y - 16.0)
	if disabled:
		draw_rect(Rect2(center + Vector2(-6, -2), Vector2(12, 9)), UiPalette.TEXT_DIM)
		draw_arc(center + Vector2(0, -2), 4.0, PI, TAU, 8, UiPalette.TEXT_DIM, 2.0)
		return
	for i in Campaign.STARS_MAX:
		var points := _star(center + Vector2((i - 1) * STAR_GAP, 0))
		if i < stars:
			draw_colored_polygon(points, UiPalette.PRIMARY)
		points.append(points[0])
		draw_polyline(points, UiPalette.TEXT, 1.0)


static func _star(center: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var radius := STAR_RADIUS if i % 2 == 0 else STAR_RADIUS * 0.45
		points.append(center + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * radius)
	return points
