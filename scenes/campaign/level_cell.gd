class_name LevelCell
extends Button
## One level of the campaign map: its number, then its stars (drawn, the font has no star glyph)
## or a padlock while it is closed. The level to play is amber; a Guardian is bigger, in a gold
## frame. Display only.

const SIZE := Vector2(68, 64)
const GUARDIAN_SIZE := Vector2(84, 72)
const STAR_RADIUS := 6.0
const STAR_GAP := 16.0
const LOCKED_TINT := Color(0.75, 0.75, 0.75)

var stars := 0
## A locked level still takes taps, to tell its condition.
var locked := false
## A story scene of this level is still to be read: a small scroll in the corner.
var story := false
var _guardian := false


func _init() -> void:
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_NONE
	# Lets a finger drag scroll the map.
	mouse_filter = Control.MOUSE_FILTER_PASS


func show_level(number: int, won_stars: int, unlocked: bool, current := false,
		guardian := false, unread_story := false) -> void:
	# The empty second line leaves room for the drawing.
	text = "%d\n " % number
	stars = won_stars
	locked = not unlocked
	_guardian = guardian
	story = unread_story and not locked
	custom_minimum_size = GUARDIAN_SIZE if guardian else SIZE
	theme_type_variation = &"PrimaryButton" if current else &""
	self_modulate = LOCKED_TINT if locked else Color.WHITE
	queue_redraw()


func is_current() -> bool:
	return theme_type_variation == &"PrimaryButton"


func _draw() -> void:
	if _guardian:
		draw_rect(Rect2(Vector2.ZERO, size).grow(1.0), UiPalette.GOLD, false, 2.0)
	if story:
		_draw_scroll(Vector2(size.x - 14.0, 4.0))
	var center := Vector2(size.x / 2.0, size.y - 16.0)
	if locked:
		draw_rect(Rect2(center + Vector2(-6, -2), Vector2(12, 9)), UiPalette.TEXT_DIM)
		draw_arc(center + Vector2(0, -2), 4.0, PI, TAU, 8, UiPalette.TEXT_DIM, 2.0)
		return
	var edge := UiPalette.PRIMARY_TEXT if is_current() else UiPalette.TEXT
	for i in Campaign.STARS_MAX:
		var points := _star(center + Vector2((i - 1) * STAR_GAP, 0))
		if i < stars:
			draw_colored_polygon(points, UiPalette.GOLD)
		points.append(points[0])
		draw_polyline(points, edge, 1.0)


## A little scroll: paper with two rolled ends and a line of text.
func _draw_scroll(top_left: Vector2) -> void:
	draw_rect(Rect2(top_left + Vector2(0, 2), Vector2(10, 8)), UiPalette.GOLD)
	draw_rect(Rect2(top_left, Vector2(10, 3)), UiPalette.TEXT)
	draw_rect(Rect2(top_left + Vector2(0, 9), Vector2(10, 3)), UiPalette.TEXT)
	draw_line(top_left + Vector2(2, 6), top_left + Vector2(8, 6), UiPalette.BACKGROUND, 1.0)


static func _star(center: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var radius := STAR_RADIUS if i % 2 == 0 else STAR_RADIUS * 0.45
		points.append(center + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * radius)
	return points
