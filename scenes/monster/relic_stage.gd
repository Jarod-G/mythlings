class_name RelicStage
extends Control
## The top of the relics screen (#1010): the landscape of the monster's element, the monster on its
## element islet in the middle and its two relics in round sockets linked to it. Display only.

const PICTURE := "res://assets/sprites/ambiance/el_%s.png"
const SOCKET := 72.0
## Below the header: a monster never climbs over this.
const TOP := 60.0
## Scale of the islet, by half steps (whole sprite pixels), and the height one step of 1 asks.
const ISLET_SCALES := Vector2(2.0, 2.5)
const HEIGHT_PER_SCALE := 120.0
## Islet units under the feet of the monster.
const ISLET_UNDER := 38.0
## Height at which the picture has faded into the panel color.
const FADE := 72.0
const LINK_WIDTH := 4.0
const JUMP := 14.0

var _picture: Texture2D
var _islet := ElementIslet.new()
var _sockets: Array[Button] = []
var _captions: Array[Label] = []
var _filled: Array[bool] = []


func _init() -> void:
	clip_contents = true
	size_flags_vertical = SIZE_EXPAND_FILL
	custom_minimum_size.y = 216.0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_islet.size = ElementIslet.SIZE
	add_child(_islet)
	var group := ButtonGroup.new()
	for i in PlayerState.RELIC_SLOTS:
		var socket := Button.new()
		socket.toggle_mode = true
		socket.button_group = group
		socket.size = Vector2(SOCKET, SOCKET)
		socket.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		socket.expand_icon = true
		socket.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		socket.draw.connect(_draw_socket.bind(i))
		add_child(socket)
		_sockets.append(socket)
		var caption := Label.new()
		caption.theme_type_variation = &"SmallLabel"
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_constant_override("outline_size", 4)
		caption.add_theme_color_override("font_outline_color", UiPalette.OUTLINE)
		add_child(caption)
		_captions.append(caption)
		_filled.append(false)
	resized.connect(_place)


func show_monster(monster_id: String, element: String) -> void:
	_picture = load(PICTURE % element)
	_islet.element_id = element
	_islet.show_monster(monster_id, element, true)
	_place()


## What slot `slot` wears: `icon` null is an empty socket.
func show_socket(slot: int, icon: Texture2D, caption: String) -> void:
	_filled[slot] = icon != null
	_sockets[slot].icon = icon
	_sockets[slot].tooltip_text = caption
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		_sockets[slot].add_theme_stylebox_override(state,
				_ring(state.ends_with("pressed"), _filled[slot]))
	_captions[slot].text = caption
	_sockets[slot].queue_redraw()
	_place()


func get_socket(slot: int) -> Button:
	return _sockets[slot]


## The relic of `slot` jumps in its socket with a glint of light; nothing moves with reduced motion.
func celebrate(slot: int) -> void:
	if Motion.is_reduced():
		return
	var socket := _sockets[slot]
	var rest := _socket_position(slot)
	var tween := socket.create_tween()
	tween.tween_property(socket, "position:y", rest.y - JUMP, 0.14).set_ease(Tween.EASE_OUT)
	tween.tween_property(socket, "position:y", rest.y, 0.14).set_ease(Tween.EASE_IN)
	Motion.sparkle(socket)


func _socket_position(slot: int) -> Vector2:
	var x := 12.0 if slot == 0 else size.x - SOCKET - 12.0
	return Vector2(x, size.y - SOCKET - 32.0)


func _islet_scale() -> float:
	return clampf(floorf(size.y / HEIGHT_PER_SCALE * 2.0) / 2.0, ISLET_SCALES.x, ISLET_SCALES.y)


## Where the monster stands: the islet rests on the bottom of the stage.
func _feet() -> float:
	return size.y - ISLET_UNDER * _islet_scale() - 8.0


func _place() -> void:
	var zoom := _islet_scale()
	_islet.scale = Vector2.ONE * zoom
	_islet.position = Vector2(roundf((size.x - ElementIslet.SIZE.x * zoom) / 2.0),
			roundf(_feet() - ElementIslet.FEET * zoom))
	_islet.fit_height((_feet() - TOP) / zoom - ElementIslet.FLOAT_PIXELS)
	for i in _sockets.size():
		_sockets[i].position = _socket_position(i)
		var width := SOCKET + 56.0
		# Centred under the socket, never past the edge of the screen.
		var x := _sockets[i].position.x + (SOCKET - width) / 2.0
		_captions[i].position = Vector2(clampf(x, 4.0, maxf(4.0, size.x - width - 4.0)), size.y - 28.0)
		_captions[i].size = Vector2(width, 20.0)
	queue_redraw()


func _draw() -> void:
	if _picture:
		# One picture over the whole stage, at a whole zoom: never mirrored under itself.
		var zoom := maxf(AmbiancePicture.SCALE, ceilf(size.y / _picture.get_height()))
		var at := Vector2(roundf((size.x - _picture.get_width() * zoom) / 2.0), 0.0)
		AmbiancePicture.cover(self, _picture, at, size, zoom)
	var clear := Color(UiPalette.BACKGROUND, 0.0)
	draw_polygon([Vector2(0, size.y - FADE), Vector2(size.x, size.y - FADE), size,
			Vector2(0, size.y)], [clear, clear, UiPalette.BACKGROUND, UiPalette.BACKGROUND])
	var heart := Vector2(size.x / 2.0, _feet() - 24.0 * _islet_scale())
	for i in _sockets.size():
		draw_line(heart, _socket_position(i) + Vector2(SOCKET, SOCKET) / 2.0,
				UiPalette.PRIMARY if _filled[i] else UiPalette.PANEL_LIGHT, LINK_WIDTH)


## The dashed rim and the plus of an empty socket.
func _draw_socket(slot: int) -> void:
	if _filled[slot]:
		return
	var socket := _sockets[slot]
	var center := socket.size / 2.0
	for i in 12:
		var from := TAU * i / 12.0
		socket.draw_arc(center, SOCKET / 2.0 - 2.0, from, from + TAU / 20.0, 4, UiPalette.GOLD, 3.0)
	socket.draw_rect(Rect2(center - Vector2(12, 3), Vector2(24, 6)), UiPalette.GOLD)
	socket.draw_rect(Rect2(center - Vector2(3, 12), Vector2(6, 24)), UiPalette.GOLD)


## An empty socket has no solid rim: `_draw_socket` dashes it.
static func _ring(picked: bool, filled: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.PANEL
	box.set_corner_radius_all(int(SOCKET / 2.0))
	box.set_border_width_all(4)
	box.border_color = UiPalette.GOLD if picked else UiPalette.MUTED
	if not filled:
		box.border_color = Color.TRANSPARENT
	box.set_content_margin_all(12)
	if picked:
		box.shadow_color = Color(UiPalette.GOLD, 0.55)
		box.shadow_size = 8
	return box
