class_name ConteurSprite
extends Control
## The Storyteller as a paper doll (E16-12): the base and one layer per gear slot. Display only. The
## base is the worn outfit, animated (#1017, `ConteurArt`); its 64 frames stand with their feet on
## those of the 48 canvas of the gear and poses (docs/ART_CONTEUR.md). A worn item shows only once
## its art exists (`<slot>_<model>.png`); `placeholders` draws a simple shape instead, for the
## prototype captures. A one-frame base breathes, the whole doll as one block. With "reduce motion"
## or `still`, every strip stays on its first picture.

const FRAME := 48
const DIR := "res://assets/sprites/storyteller"
const SHADER := preload("res://ui/components/conteur_sprite.gdshader")
const DEFAULT_LOOK := "default"
## Story poses with an animation of their own; the others are drawings in the base clothes only.
const POSE_ANIMATIONS := {"talk": ConteurArt.TALK, "happy": ConteurArt.JOY}
const IDLE_FPS := 6.0
const BREATH_SECONDS := 2.5
## Vertical stretch and rise (in art pixels) at the top of a breath.
const BREATH_STRETCH := 0.03
const BREATH_BOB := 1.0
## Rows above the bottom edge of the soles (docs/ART_CONTEUR.md), the pivot of the breath.
const FEET_ROW := 45
## Back to front.
const LAYERS: Array[String] = ["cape", "base", "boots", "robe", "hat", "grimoire"]
## [dark, mid, light] of each rarity.
const PALETTES := {
	"common": [Color("4a4a52"), Color("77777f"), Color("aaaab0")],
	"rare": [Color("23456e"), Color("3a72b0"), Color("7ab4e8")],
	"epic": [Color("4a2a6e"), Color("7a48ae"), Color("b88ae0")],
	"legendary": [Color("8a5a14"), Color("cc9428"), Color("f6cf5c")],
	"mythic": [Color("8a1f3c"), Color("d0405c"), Color("ff96a0")],
}
const GLOW_PLUS_5 := Color(1.0, 0.93, 0.7, 0.45)
const GLOW_PLUS_10 := Color(1.0, 0.85, 0.35, 0.85)
## Placeholder shapes on the 48x48 canvas: rect -> key colour (0 dark, 1 mid, 2 light).
const SHAPES := {
	"cape": [[Rect2i(14, 20, 20, 22), 0], [Rect2i(16, 22, 16, 18), 1]],
	"boots": [[Rect2i(17, 41, 6, 4), 0], [Rect2i(25, 41, 6, 4), 0], [Rect2i(18, 41, 4, 1), 2],
			[Rect2i(26, 41, 4, 1), 2]],
	"robe": [[Rect2i(18, 25, 12, 16), 1], [Rect2i(16, 35, 16, 6), 0], [Rect2i(23, 26, 2, 14), 2]],
	"hat": [[Rect2i(14, 11, 20, 3), 0], [Rect2i(18, 6, 12, 5), 1], [Rect2i(18, 9, 12, 2), 2]],
	"grimoire": [[Rect2i(30, 28, 9, 11), 0], [Rect2i(31, 29, 7, 9), 1], [Rect2i(33, 32, 3, 3), 2]],
}
## Where the mythic sparkles sit, per slot, on the canvas.
const SPARKS := {
	"cape": [Vector2(14, 30), Vector2(34, 24)], "boots": [Vector2(16, 40), Vector2(32, 43)],
	"robe": [Vector2(17, 27), Vector2(31, 36)], "hat": [Vector2(15, 7), Vector2(33, 9)],
	"grimoire": [Vector2(40, 28), Vector2(29, 39)],
}

var placeholders := false
var still := false

## "" = the worn outfit.
var _outfit := ""
var _shown_outfit := ""
var _animation := ConteurArt.IDLE
## A look or a pose with its own 48 drawing, instead of the outfit.
var _look_art: Texture2D
var _pose_art: Texture2D
var _layers := {}
var _frames := {}
## Holds the layers: the breath moves it, the bounce moves the whole control.
var _body := Control.new()
var _sparks := Control.new()
var _time := 0.0
var _mythic: Array[String] = []


func _init() -> void:
	custom_minimum_size = Vector2(FRAME, FRAME)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_body)
	for layer in LAYERS:
		var rect := TextureRect.new()
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rect.visible = false
		_body.add_child(rect)
		_layers[layer] = rect
	_sparks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sparks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sparks.draw.connect(_draw_sparks)
	_body.add_child(_sparks)
	resized.connect(_place_base)
	_show_base()


## A look without its own art shows the outfit.
func set_look(look: String) -> void:
	_look_art = null if look == DEFAULT_LOOK else _art("base_%s_south" % look)
	_show_base()


## Shows `outfit` instead of the worn one ("" = the worn one again).
func set_outfit(outfit: String) -> void:
	_outfit = outfit
	_show_base()


func get_outfit() -> String:
	return _shown_outfit


## `animation` is one of `ConteurArt`'s.
func play(animation: String) -> void:
	_pose_art = null
	if animation != _animation:
		_time = 0.0
	_animation = animation
	_show_base()


func get_animation() -> String:
	return _animation


## A story pose: an animation when it has one, else `pose_<pose>.png` (three quarters, facing right,
## docs/ART_CONTEUR.md) in the base outfit; another outfit keeps idle. An unknown pose changes
## nothing.
func set_pose(pose: String) -> void:
	var texture := _art("pose_%s" % pose)
	if texture == null:
		return
	if POSE_ANIMATIONS.has(pose):
		play(POSE_ANIMATIONS[pose])
		return
	play(ConteurArt.IDLE)
	if _shown_outfit == PlayerState.BASE_OUTFIT:
		_pose_art = texture
		_show_base()


## `equipped`: slot -> item key "model:rarity:plus" or null (PlayerState.get_equipped()).
func set_equipped(equipped: Dictionary) -> void:
	_mythic.clear()
	for slot: String in SHAPES:
		var key: Variant = equipped.get(slot)
		var parts: PackedStringArray = str(key).split(":") if key != null else PackedStringArray()
		var texture: Texture2D = null
		if parts.size() == 3 and PALETTES.has(parts[1]):
			texture = _art("%s_%s" % [slot, parts[0]])
			if texture == null and placeholders:
				texture = _placeholder(slot)
		_set_frames(slot, texture)
		if texture == null:
			continue
		var material := ShaderMaterial.new()
		material.shader = SHADER
		var ramp: Array = PALETTES[parts[1]]
		material.set_shader_parameter("dark", ramp[0])
		material.set_shader_parameter("mid", ramp[1])
		material.set_shader_parameter("light", ramp[2])
		var plus := int(parts[2])
		material.set_shader_parameter("glow",
				GLOW_PLUS_10 if plus >= 10 else GLOW_PLUS_5 if plus >= 5 else Color(0, 0, 0, 0))
		_layers[slot].material = material
		if parts[1] == "mythic":
			_mythic.append(slot)
	_sparks.queue_redraw()


## The small hop of a new item.
func bounce() -> void:
	pivot_offset = Vector2(size.x / 2.0, size.y)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.1, 0.9), 0.08)
	tween.tween_property(self, "scale", Vector2(0.95, 1.08), 0.1)
	tween.tween_property(self, "scale", Vector2.ONE, 0.1)


func get_body() -> Control:
	return _body


## The layer's picture, for the screens and tests.
func get_layer(layer: String) -> TextureRect:
	return _layers[layer]


func get_sparkling() -> Array[String]:
	return _mythic.duplicate()


func _notification(what: int) -> void:
	# A size set before the tree sends no `resized`.
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_READY:
		_place_base()
	# The player may have changed clothes since this screen was last shown.
	if (what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE) \
			and _outfit == "" and ConteurArt.worn() != _shown_outfit:
		_show_base()


func _process(delta: float) -> void:
	_time += delta
	var held := still or Motion.is_reduced()
	for layer: String in _frames:
		var frames: Array = _frames[layer]
		if frames.size() > 1:
			var fps: float = ConteurArt.FPS[_animation] if layer == "base" else IDLE_FPS
			_layers[layer].texture = frames[0 if held else int(_time * fps) % frames.size()]
	if not _mythic.is_empty():
		_sparks.queue_redraw()
	_breathe()


func _breathe() -> void:
	var wave := 0.0
	if _frames.get("base", []).size() == 1 and not still and not Motion.is_reduced():
		wave = 0.5 - 0.5 * cos(TAU * _time / BREATH_SECONDS)
	var unit := minf(_body.size.x, _body.size.y) / FRAME
	var top := (_body.size.y - FRAME * unit) / 2.0
	_body.pivot_offset = Vector2(_body.size.x / 2.0, top + FEET_ROW * unit)
	_body.scale = Vector2(1.0, 1.0 + BREATH_STRETCH * wave)
	_body.position = Vector2(0.0, -roundf(BREATH_BOB * wave) * unit)


func _draw_sparks() -> void:
	var unit := minf(_sparks.size.x, _sparks.size.y) / FRAME
	var origin := (_sparks.size - Vector2(FRAME, FRAME) * unit) / 2.0
	for i in _mythic.size():
		var points: Array = SPARKS[_mythic[i]]
		var at: Vector2 = points[int(_time * 2.0 + i) % points.size()]
		var centre := origin + at * unit
		var color := Color(1, 0.97, 0.85, 0.5 + 0.5 * absf(sin(_time * 4.0 + i)))
		_sparks.draw_rect(Rect2(centre - Vector2(0.5, 1.5) * unit, Vector2(1, 3) * unit), color)
		_sparks.draw_rect(Rect2(centre - Vector2(1.5, 0.5) * unit, Vector2(3, 1) * unit), color)


## The base layer: the pose or look drawing if there is one, else the outfit's strip.
func _show_base() -> void:
	_shown_outfit = _outfit if _outfit != "" else ConteurArt.worn()
	var own := _pose_art if _pose_art else _look_art
	if own:
		_set_frames("base", own)
	else:
		var frames := ConteurArt.frames(_shown_outfit, _animation)
		_frames["base"] = frames
		_layers["base"].texture = frames[0]
		_layers["base"].visible = true
	_place_base()


## A 64 frame overflows the control, its feet on the ones of the 48 canvas; a 48 drawing fills it.
func _place_base() -> void:
	var rect: TextureRect = _layers["base"]
	if _pose_art or _look_art:
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	var side := size if size != Vector2.ZERO else custom_minimum_size
	var unit := minf(side.x, side.y) / FRAME
	var at := (side - Vector2(FRAME, FRAME) * unit) / 2.0 + Vector2(
			(FRAME - ConteurArt.FRAME) / 2.0, FEET_ROW - ConteurArt.FEET_ROW) * unit
	rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
	rect.position = at
	rect.size = Vector2.ONE * ConteurArt.FRAME * unit


## A strip of FRAME-wide frames is an idle animation.
func _set_frames(layer: String, texture: Texture2D) -> void:
	var rect: TextureRect = _layers[layer]
	rect.visible = texture != null
	var frames := []
	if texture != null:
		var count := maxi(texture.get_width() / FRAME, 1)
		for i in count:
			if count == 1:
				frames.append(texture)
				break
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(i * FRAME, 0, FRAME, FRAME)
			frames.append(atlas)
	_frames[layer] = frames
	rect.texture = frames[0] if not frames.is_empty() else null


static func _art(file: String) -> Texture2D:
	var path := "%s/%s.png" % [DIR, file]
	return load(path) if ResourceLoader.exists(path) else null


static func _placeholder(slot: String) -> Texture2D:
	var keys := [Color8(127, 0, 127), Color8(191, 0, 191), Color8(255, 0, 255)]
	var image := Image.create_empty(FRAME, FRAME, false, Image.FORMAT_RGBA8)
	for shape: Array in SHAPES[slot]:
		image.fill_rect(shape[0], keys[shape[1]])
	return ImageTexture.create_from_image(image)
