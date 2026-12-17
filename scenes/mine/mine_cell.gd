class_name MineCell
extends Button
## One cell of the mine (E17-4): rock (hard rock darker) while closed, a dark hollow once dug with
## what it held, a faint hint of it when a lantern lit it. A cell next to an open one has an amber
## edge. Display only.

const SIZE := 44
const GRID := 11
const VARIANTS := 4
## Room kept for the edge around the ground.
const INSET := 2
const ROCK := Color("6d6b78")
const HARD := Color("3b3c4c")
const HOLLOW_COLOR := Color("2a201b")
const EDGE_SHAPES := {"dug": Color("120e0c"), "ready": UiPalette.PRIMARY, "rock": Color("2a2733")}
## Icon of each content (UiIcons id).
const ICONS := {"gold": "currency_gold", "cloth": "currency_cloth",
		"mist_thread": "currency_mist_thread", "awakening_shards": "currency_awakening_shards",
		"dynamite": "tool_dynamite", "drill": "tool_drill", "lantern": "tool_lantern",
		"page": "mine_page", "chest": "mine_chest"}

static var _textures := {}

var index := 0
var _ground := TextureRect.new()
var _icon := TextureRect.new()
var _open := false
var _content := ""
var _hard := false
var _ready_to_dig := false


func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	focus_mode = FOCUS_NONE
	clip_contents = true
	for node: TextureRect in [_ground, _icon]:
		node.set_anchors_preset(PRESET_FULL_RECT)
		node.offset_left = INSET
		node.offset_top = INSET
		node.offset_right = -INSET
		node.offset_bottom = -INSET
		node.mouse_filter = MOUSE_FILTER_IGNORE
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(node)
	_ground.stretch_mode = TextureRect.STRETCH_SCALE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED


## `open` cells show what they held, closed ones their rock; `revealed` ones (lantern) hint at
## their content; `ready_to_dig` is a closed cell that can be dug now.
func show_cell(open: bool, hard: bool, content: String, revealed: bool, ready_to_dig: bool) -> void:
	_open = open
	_content = content
	_hard = hard
	_ready_to_dig = ready_to_dig
	var shape := "dug" if open else ("ready" if ready_to_dig else "rock")
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = EDGE_SHAPES[shape]
	style.set_border_width_all(INSET)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"focus"]:
		add_theme_stylebox_override(state, style)
	_ground.texture = ground_texture(open, hard, index)
	var icon_id: String = ICONS.get(content, "")
	var shown := icon_id != "" and (open or revealed or content == "chest")
	_icon.texture = UiIcons.texture(icon_id, 24) if shown else null
	# Held loot is faded once taken; a hint through the rock is fainter and warm.
	_icon.modulate = Color(1, 1, 1, 0.55) if open else Color(1.0, 0.85, 0.5, 0.55 if revealed else 0.4)
	_ground.modulate = Color.WHITE if open or ready_to_dig else Color(0.8, 0.8, 0.85)


func is_open() -> bool:
	return _open


func is_hard() -> bool:
	return _hard


func is_ready_to_dig() -> bool:
	return _ready_to_dig


## The content shown on the cell: its icon id, "" for none.
func get_icon_id() -> String:
	return ICONS.get(_content, "") if _icon.texture != null else ""


## The 11x11 pixel ground of a cell, at x4: stone, hard stone with cracks, or a dug hollow.
static func ground_texture(open: bool, hard: bool, cell: int) -> Texture2D:
	var key := "%s_%s_%d" % [open, hard, cell % VARIANTS]
	if _textures.has(key):
		return _textures[key]
	var rng := Rng.new(cell % VARIANTS + (7 if hard else 0) + (13 if open else 0))
	var base := HOLLOW_COLOR if open else (HARD if hard else ROCK)
	var image := Image.create(GRID, GRID, false, Image.FORMAT_RGBA8)
	for y in GRID:
		for x in GRID:
			var shade := rng.int_range(-3, 3) * 0.025
			image.set_pixel(x, y, base.lightened(shade) if shade > 0 else base.darkened(-shade))
	if hard and not open:
		var x := rng.int_range(2, 7)
		for y in GRID:
			image.set_pixel(clampi(x + (y % 3) - 1, 0, GRID - 1), y, Color("1c1d28"))
	image.resize(SIZE, SIZE, Image.INTERPOLATE_NEAREST)
	var texture := ImageTexture.create_from_image(image)
	_textures[key] = texture
	return texture
