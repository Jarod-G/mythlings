class_name MineCell
extends Button
## One cell of the mine (E17-4): rock (hard rock dark with studs) while closed, cracked and edged in
## amber when it can be dug, a hollow once dug with what it held, a faint hint of it when a lantern
## lit it. Rewards are crystals with a face (29/12). Display only.

const SIZE := 44
const VARIANTS := 4
## Room kept for the edge around the ground.
const INSET := 2
const EDGE_SHAPES := {"dug": Color("120e0c"), "ready": UiPalette.PRIMARY, "rock": Color("2a2733")}
## Icon of each content (UiIcons id).
const ICONS := {"gold": "currency_gold", "cloth": "currency_cloth",
		"mist_thread": "currency_mist_thread", "awakening_shards": "currency_awakening_shards",
		"dynamite": "tool_dynamite", "drill": "tool_drill", "lantern": "tool_lantern",
		"page": "mine_page", "chest": "mine_chest"}

const ART := "res://assets/sprites/mine/%s.png"
## Mirrored grounds, so that a wall does not repeat.
static var _grounds := {}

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
	_ground.texture = ground_texture(ground_of(open, hard, ready_to_dig), index)
	var icon_id: String = ICONS.get(content, "")
	var shown := icon_id != "" and (open or revealed or content == "chest")
	_icon.texture = load(ART % content) if shown else null
	# Held loot is faded once taken; a hint through the rock is fainter and warm.
	_icon.modulate = Color(1, 1, 1, 0.85) if open else Color(1.0, 0.85, 0.5, 0.55 if revealed else 0.4)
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


## The picture of the ground: "hollow", "rock_hard", "rock_ready" or "rock".
static func ground_of(open: bool, hard: bool, ready_to_dig: bool) -> String:
	if open:
		return "hollow"
	if hard:
		return "rock_hard"
	return "rock_ready" if ready_to_dig else "rock"


static func ground_texture(id: String, cell: int) -> Texture2D:
	var variant := cell % VARIANTS
	var key := "%s_%d" % [id, variant]
	if not _grounds.has(key):
		var image: Image = (load(ART % id) as Texture2D).get_image()
		if variant % 2:
			image.flip_x()
		if variant >= 2 and id != "hollow":
			image.flip_y()
		_grounds[key] = ImageTexture.create_from_image(image)
	return _grounds[key]
