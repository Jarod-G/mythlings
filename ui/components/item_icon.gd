class_name ItemIcon
extends PanelContainer
## The icon of a gear item (E16, #696): its art in a rarity-coloured frame, with the "+N" forge badge.
## Art: `icons/<model>.png` (32x32, #697), else the worn layer `<slot>_<model>.png` cropped to its
## pixels, else the slot glyph. Display only; put it left of the item name.

const ICON_DIR := "res://assets/sprites/storyteller/icons"
const SIZE := 40.0

static var _art_cache := {}

var model := ""
var rarity := ""
var plus := 0

var _art := TextureRect.new()
var _badge := Label.new()
var _frame := StyleBoxFlat.new()


func _init(p_slot := "", p_model := "", p_rarity := "common", p_plus := 0) -> void:
	model = p_model
	rarity = p_rarity
	plus = p_plus
	custom_minimum_size = Vector2(SIZE, SIZE)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.set_corner_radius_all(6)
	_frame.set_border_width_all(2)
	_frame.set_content_margin_all(3)
	_frame.border_color = GearTile.rarity_color(rarity)
	_frame.bg_color = UiPalette.BACKGROUND.lerp(_frame.border_color, 0.18)
	add_theme_stylebox_override(&"panel", _frame)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	var palette: Array = ConteurSprite.PALETTES.get(rarity, ConteurSprite.PALETTES["common"])
	var texture := art(model, p_slot)
	if texture != null:
		_art.material = rarity_material(rarity)
	else:
		texture = GearTile.glyph_texture(p_slot, palette[2])
	_art.texture = texture
	_badge.text = "+%d" % plus if plus > 0 else ""
	_badge.visible = plus > 0
	_badge.theme_type_variation = &"SmallLabel"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_theme_color_override(&"font_color", UiPalette.GOLD)
	_badge.add_theme_color_override(&"font_outline_color", UiPalette.OUTLINE)
	_badge.add_theme_constant_override(&"outline_size", 4)
	_badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 1)
	_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_badge)


## The shader that paints an item art in the ramp of `of_rarity`.
static func rarity_material(of_rarity: String) -> ShaderMaterial:
	var palette: Array = ConteurSprite.PALETTES.get(of_rarity, ConteurSprite.PALETTES["common"])
	var material := ShaderMaterial.new()
	material.shader = ConteurSprite.SHADER
	material.set_shader_parameter("dark", palette[0])
	material.set_shader_parameter("mid", palette[1])
	material.set_shader_parameter("light", palette[2])
	return material


## "model:rarity:plus" key, as `PlayerState.gear_key` writes it.
static func from_key(slot: String, key: String) -> ItemIcon:
	var parts := key.split(":")
	return ItemIcon.new(slot, parts[0], parts[1], int(parts[2]) if parts.size() > 2 else 0)


## The model's art, trimmed to its pixels; null when it has none yet.
static func art(of_model: String, slot: String) -> Texture2D:
	var cache_key := "%s:%s" % [slot, of_model]
	if _art_cache.has(cache_key):
		return _art_cache[cache_key]
	var texture: Texture2D = null
	var icon := "%s/%s.png" % [ICON_DIR, of_model]
	var layer := "%s/%s_%s.png" % [ConteurSprite.DIR, slot, of_model]
	if ResourceLoader.exists(icon):
		texture = load(icon)
	elif ResourceLoader.exists(layer):
		var sheet: Texture2D = load(layer)
		var first := Rect2i(0, 0, mini(ConteurSprite.FRAME, sheet.get_width()), sheet.get_height())
		var used := sheet.get_image().get_region(first).get_used_rect()
		if used.size.x > 0:
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(used)
			texture = atlas
	_art_cache[cache_key] = texture
	return texture


func has_art() -> bool:
	return _art.material != null


func get_badge_text() -> String:
	return _badge.text if _badge.visible else ""
