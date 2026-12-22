class_name ShopStall
extends Control
## The top of a shop (#764): its own stall from the Marché picture at three times, the merchant
## stirring behind the counter, a short line in a bubble, and room for the balance beside it. Loaded
## once the shop shows. The merchant stays still with reduced motion. Display only.

const ART := "res://assets/sprites/ambiance/market.png"
const STRIP := "res://assets/sprites/home_%s.png"
const SCALE := 3.0
const HEIGHT := 216.0
const FADE := 56.0
const FRAME := 32
const FPS := 6.0
## Kind -> the stall cut out of the art, where its merchant is painted in it, and which frame of the
## strip that is.
const STALLS := {
	"wisp": {"crop": Rect2(0, 22, 62, 72), "at": Vector2i(15, 44), "painted": 0},
	"bat": {"crop": Rect2(59, 22, 62, 72), "at": Vector2i(73, 45), "painted": 1},
}
## Left edge of the column of the bubble and the balance.
const SIDE_X := 190.0

var _kind: String
var _art: Texture2D
var _strip: Texture2D
var _time := 0.0
var _bubble := Label.new()
## Under the bubble: the balance and its caption.
var side := VBoxContainer.new()


func _init(kind: String) -> void:
	_kind = kind
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(PRESET_TOP_WIDE)
	offset_bottom = HEIGHT
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.position = Vector2(SIDE_X, 64)
	column.size = Vector2(362 - SIDE_X - 10, 0)
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = UiPalette.PARCHMENT
	style.set_corner_radius_all(10)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override(&"panel", style)
	_bubble.theme_type_variation = &"SmallLabel"
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.add_theme_color_override(&"font_color", UiPalette.EDGE)
	_bubble.add_theme_constant_override(&"outline_size", 0)
	panel.add_child(_bubble)
	column.add_child(panel)
	side.add_theme_constant_override("separation", 4)
	column.add_child(side)
	set_process(false)


## The merchant's line.
func say(text: String) -> void:
	_bubble.text = text


func get_line() -> String:
	return _bubble.text


func is_loaded() -> bool:
	return _art != null


func _notification(what: int) -> void:
	if what != NOTIFICATION_VISIBILITY_CHANGED and what != NOTIFICATION_ENTER_TREE:
		return
	if is_visible_in_tree() and _art == null:
		_load()
	set_process(is_visible_in_tree() and not Motion.is_reduced())
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


## The art with the painted merchant taken off the stall (each of its pixels takes the colour of the
## wall beside it, on the same row), so that the moving one leaves no ghost.
func _load() -> void:
	_strip = load(STRIP % _kind)
	var stall: Dictionary = STALLS[_kind]
	var image := (load(ART) as Texture2D).get_image()
	image.decompress()
	var frames := _strip.get_image()
	frames.decompress()
	var at: Vector2i = stall["at"]
	var painted: int = stall["painted"] * FRAME
	for y in FRAME:
		var first := -1
		for x in FRAME:
			if frames.get_pixel(painted + x, y).a > 0.5:
				if first < 0:
					first = x
				var wall := image.get_pixel(maxi(at.x + first - 2, 0), at.y + y)
				image.set_pixel(at.x + x, at.y + y, wall)
	_art = ImageTexture.create_from_image(image)


func _draw() -> void:
	if _art == null:
		return
	var stall: Dictionary = STALLS[_kind]
	var crop: Rect2 = stall["crop"]
	draw_texture_rect_region(_art, Rect2(Vector2.ZERO, crop.size * SCALE), crop)
	var frame: int = stall["painted"] if Motion.is_reduced() else int(_time * FPS) % 4
	draw_texture_rect_region(_strip, Rect2((Vector2(stall["at"]) - crop.position) * SCALE,
			Vector2.ONE * FRAME * SCALE), Rect2(frame * FRAME, 0, FRAME, FRAME))
	var clear := Color(ScreenBanner.BACKGROUND, 0.0)
	var width := crop.size.x * SCALE
	draw_polygon(PackedVector2Array([Vector2(0, HEIGHT - FADE), Vector2(width, HEIGHT - FADE),
			Vector2(width, HEIGHT), Vector2(0, HEIGHT)]), PackedColorArray(
			[clear, clear, ScreenBanner.BACKGROUND, ScreenBanner.BACKGROUND]))
