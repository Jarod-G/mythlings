class_name LevelCell
extends Button
## One level of the campaign map (#805): a round point with its number, its stars under it (drawn,
## the font has no star glyph) or a padlock while it is closed. The level to play is amber in a
## soft ring; a Guardian is bigger, its monster over it. Display only.

const SIZE := Vector2(56, 62)
const GUARDIAN_SIZE := Vector2(72, 78)
## Under the circle, the room the stars take past it.
const STAR_ROOM := 6.0
const PORTRAIT := Vector2(64, 64)
const RING := Color(1.0, 0.95, 0.75, 0.45)
const STAR_RADIUS := 6.0
const STAR_GAP := 14.0

var stars := 0
## A locked level still takes taps, to tell its condition.
var locked := false
## A story scene of this level is still to be read: a small scroll in the corner.
var story := false
## The monster of the weekly hunt can be captured here: a small star on the point.
var hunted := false
## The region Titan stands here: a framed medallion instead of the round point (#899).
var titan := false
var _crown: Control
var _plate: TitanPlate
var _guardian := false
var _monster: MonsterPortrait
var _back := RID()


func _init() -> void:
	custom_minimum_size = SIZE
	focus_mode = Control.FOCUS_NONE
	# Lets a finger drag scroll the map.
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_font_size_override("font_size", 18)


## The middle of its round point, in the cell.
func centre() -> Vector2:
	return Vector2(custom_minimum_size.x / 2.0, (custom_minimum_size.y - STAR_ROOM) / 2.0)


## The monster of a Guardian, standing on its point.
func show_guardian(monster_id: String, element: String, owned: bool) -> void:
	if _monster == null:
		_monster = MonsterPortrait.new()
		_monster.usual_colours = true
		_monster.size = PORTRAIT
		add_child(_monster)
	_monster.position = Vector2((custom_minimum_size.x - PORTRAIT.x) / 2.0, 4.0 - PORTRAIT.y)
	_monster.show_monster(monster_id, element, owned)


## The medallion of a region Titan: darkened until the level opens, crowned once beaten.
## Call after `show_level`.
func show_titan(monster_id: String, element: String) -> void:
	titan = true
	show_guardian(monster_id, element, true)
	_monster.position = (centre() - PORTRAIT / 2.0).round()
	_monster.mouse_filter = MOUSE_FILTER_IGNORE
	_monster.modulate = Color(0.5, 0.5, 0.55) if locked else Color.WHITE
	text = ""
	if _crown == null:
		_crown = Control.new()
		_crown.mouse_filter = MOUSE_FILTER_IGNORE
		_crown.draw.connect(_draw_crown)
		add_child(_crown)
	_crown.position = Vector2(custom_minimum_size.x / 2.0, 0.0)
	_crown.visible = stars > 0
	queue_redraw()


func has_crown() -> bool:
	return _crown != null and _crown.visible


func is_darkened() -> bool:
	return titan and _monster.modulate != Color.WHITE


## The « Niveau max +n » plate at the right of the medallion; 0 takes it away.
func show_plate(step: int) -> void:
	if _plate == null:
		_plate = TitanPlate.new()
		add_child(_plate)
	_plate.show_step(step)
	_plate.position = Vector2(custom_minimum_size.x + 4.0,
			centre().y - _plate.get_combined_minimum_size().y / 2.0).round()


func get_plate() -> TitanPlate:
	return _plate


func get_guardian_portrait() -> MonsterPortrait:
	return _monster


func show_level(number: int, won_stars: int, unlocked: bool, current := false,
		guardian := false, unread_story := false) -> void:
	text = str(number)
	stars = won_stars
	locked = not unlocked
	_guardian = guardian
	story = unread_story and not locked
	custom_minimum_size = GUARDIAN_SIZE if guardian else SIZE
	theme_type_variation = &"SelectedButton" if current else &""
	size = custom_minimum_size
	# The circle is drawn here; the number sits in it, a little lower under a padlock.
	var box := StyleBoxEmpty.new()
	box.content_margin_bottom = STAR_ROOM
	box.content_margin_top = 14.0 if locked else 0.0
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, box)
	var ink := UiPalette.PRIMARY_TEXT if current else UiPalette.TEXT_DIM if locked \
			else UiPalette.TEXT
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color"]:
		add_theme_color_override(state, ink)
	add_theme_constant_override("outline_size", 0)
	queue_redraw()


func is_current() -> bool:
	return theme_type_variation == &"SelectedButton"


func _draw() -> void:
	var middle := centre()
	var radius := custom_minimum_size.x / 2.0 - 2.0
	if titan:
		_draw_medallion()
		return
	# Behind the text of the button.
	var back := RenderingServer.canvas_item_create()
	_clear_back()
	_back = back
	RenderingServer.canvas_item_set_parent(back, get_canvas_item())
	RenderingServer.canvas_item_set_draw_behind_parent(back, true)
	if is_current():
		RenderingServer.canvas_item_add_circle(back, middle, radius + 6.0, RING)
	RenderingServer.canvas_item_add_circle(back, middle, radius + 2.0, UiPalette.OUTLINE)
	RenderingServer.canvas_item_add_circle(back, middle, radius,
			UiPalette.GOLD if _guardian or not locked else UiPalette.MUTED)
	RenderingServer.canvas_item_add_circle(back, middle, radius - 3.0,
			UiPalette.PRIMARY if is_current() else UiPalette.BACKGROUND)
	if hunted:
		var at := Vector2(10.0, 8.0)
		draw_colored_polygon(_star(at, STAR_RADIUS + 4.0), UiPalette.OUTLINE)
		draw_colored_polygon(_star(at, STAR_RADIUS + 1.5), UiPalette.GOLD)
	if story:
		_draw_scroll(Vector2(size.x - 16.0, 0.0))
	if locked:
		var at := middle + Vector2(0, -10)
		draw_rect(Rect2(at + Vector2(-5, -1), Vector2(10, 8)), UiPalette.TEXT_DIM)
		draw_arc(at + Vector2(0, -1), 3.5, PI, TAU, 8, UiPalette.TEXT_DIM, 2.0)
		return
	if stars <= 0 and is_current():
		return
	_draw_stars(middle)


## A square frame around the Titan, its stars under it.
func _draw_medallion() -> void:
	_clear_back()
	var frame := Rect2(centre() - PORTRAIT / 2.0, PORTRAIT).grow(3.0)
	if is_current():
		draw_rect(frame.grow(5.0), RING)
	draw_rect(frame.grow(2.0), UiPalette.OUTLINE)
	draw_rect(frame, UiPalette.GOLD if not locked else UiPalette.MUTED)
	draw_rect(frame.grow(-3.0), UiPalette.BACKGROUND)
	if stars > 0:
		_draw_stars(centre())


func _draw_crown() -> void:
	var points := PackedVector2Array([Vector2(-14, 12), Vector2(-16, -2), Vector2(-7, 5),
			Vector2(0, -6), Vector2(7, 5), Vector2(16, -2), Vector2(14, 12)])
	_crown.draw_colored_polygon(points, UiPalette.GOLD)
	points.append(points[0])
	_crown.draw_polyline(points, UiPalette.OUTLINE, 2.0)


func _draw_stars(middle: Vector2) -> void:
	var line := Vector2(middle.x, size.y - STAR_RADIUS - 1.0)
	draw_rect(Rect2(line - Vector2(24, 8), Vector2(48, 16)), UiPalette.BACKGROUND)
	for i in Campaign.STARS_MAX:
		var points := _star(line + Vector2((i - 1) * STAR_GAP, 0))
		draw_colored_polygon(points, UiPalette.GOLD if i < stars else UiPalette.MUTED)


func _clear_back() -> void:
	if _back.is_valid():
		RenderingServer.free_rid(_back)
		_back = RID()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_clear_back()


## A little scroll, 16 x 16: paper a little narrower than its two rolled ends, in an outline, with a
## few lines of text.
func _draw_scroll(top_left: Vector2) -> void:
	var ink := UiPalette.BACKGROUND
	draw_rect(Rect2(top_left + Vector2(2, 0), Vector2(14, 16)).grow(1.0), ink)
	draw_rect(Rect2(top_left + Vector2(2, 0), Vector2(14, 16)), Color("e8d6a8"))
	for y in [4.0, 7.0, 10.0]:
		draw_line(top_left + Vector2(5, y), top_left + Vector2(13, y), Color("8a6a3a"), 1.0)
	for y in [0.0, 13.0]:
		draw_rect(Rect2(top_left + Vector2(0, y), Vector2(18, 3)).grow(1.0), ink)
		draw_rect(Rect2(top_left + Vector2(0, y), Vector2(18, 3)), UiPalette.GOLD)


static func _star(center: Vector2, reach := STAR_RADIUS) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		var radius := reach if i % 2 == 0 else reach * 0.45
		points.append(center + Vector2.from_angle(-PI / 2.0 + i * PI / 5.0) * radius)
	return points
