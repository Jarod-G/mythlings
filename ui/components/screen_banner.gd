class_name ScreenBanner
extends Control
## The picture behind a screen's header (#719): 180x120 art at twice its size, still, fading into
## the background, with optional soft glows. Loaded only once its screen shows. Display only.

const SIZE := Vector2(360, 240)
const SCALE := 2.0
## The art fades into this colour, over its last `FADE` pixels.
const BACKGROUND := Color("1c1714")
const FADE := 64.0
const GLOW_ALPHA := 0.22

var _path: String
var _height := SIZE.y
var _cut := 0.0
var _zoom := 1.0
var _texture: Texture2D
## {at (in the art's own pixels), radius (same), color}
var _glows: Array
## One per glow. Kept: a texture drawn must stay alive, or the canvas shows a white square.
var _lights: Array[GradientTexture2D] = []
var _fade := _gradient(PackedColorArray([Color(BACKGROUND, 0.0), BACKGROUND]))


func _init(path: String, offset_y := 0.0, glows: Array = []) -> void:
	_path = path
	_glows = glows
	_fade.fill_to = Vector2(0, 1)
	for glow: Dictionary in glows:
		var color: Color = glow["color"]
		var light := _gradient(PackedColorArray([Color(color, GLOW_ALPHA), Color(color, 0.0)]))
		light.fill = GradientTexture2D.FILL_RADIAL
		light.fill_from = Vector2(0.5, 0.5)
		light.fill_to = Vector2(1.0, 0.5)
		_lights.append(light)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_anchors_preset(PRESET_TOP_WIDE)
	offset_top = offset_y
	offset_bottom = offset_y + SIZE.y


func _notification(what: int) -> void:
	if (what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE) \
			and _texture == null and is_visible_in_tree():
		_texture = load(_path)
		queue_redraw()


## Changes the picture of the banner.
func set_art(path: String) -> void:
	if path == _path:
		return
	_path = path
	_texture = null
	if is_visible_in_tree():
		_texture = load(_path)
	queue_redraw()


func get_art() -> String:
	return _path


## Keeps only `height` pixels of the picture, `cut` of them skipped at its top, fading at the end.
func crop(height: float, cut: float) -> void:
	_height = height
	_cut = cut
	offset_bottom = offset_top + height
	queue_redraw()


## The middle of the picture, `factor` times larger, on the same width (#975).
func zoom(factor: float) -> void:
	_zoom = factor
	crop(SIZE.y * factor, 0.0)


func get_zoom() -> float:
	return _zoom


func is_loaded() -> bool:
	return _texture != null


func _draw() -> void:
	if _texture == null:
		return
	var left := roundf((size.x - SIZE.x) / 2.0)
	draw_texture_rect_region(_texture, Rect2(left, 0, SIZE.x, _height),
			Rect2(SIZE.x * (1.0 - 1.0 / _zoom) / 2.0 / SCALE, _cut / SCALE,
					SIZE.x / _zoom / SCALE, _height / _zoom / SCALE))
	for i in _glows.size():
		var radius: float = _glows[i]["radius"] * SCALE
		var at := Vector2(left, 0) + Vector2(_glows[i]["at"]) * SCALE
		draw_texture_rect(_lights[i],
				Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false)
	draw_texture_rect(_fade, Rect2(left, _height - FADE, SIZE.x, FADE), false)


static func _gradient(colors: PackedColorArray) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 1.0])
	gradient.colors = colors
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	return texture
