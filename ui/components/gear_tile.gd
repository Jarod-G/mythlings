class_name GearTile
extends VBoxContainer
## A gear slot of the Conteur tab as an item tile (E16 polish): a square with the item's art, a
## frame in its rarity colour, a "+N" forge badge, and the slot name under it. An empty slot is a
## dimmed glyph with a small "+". Display only. An item without art (#697) shows its slot glyph.

const SIZE := 64.0
const GLYPH_SCALE := 3
## 12x12 pixel glyphs: "h" main colour, "g" light.
const GLYPHS := {
	"hat": ["....hh......", "...hhhh.....", "...hhgh.....", "..hhhhhh....", "..hhhhhh....",
			"..gggggg....", ".hhhhhhhh...", "hhhhhhhhhh..", "............"],
	"robe": ["...hhhh.....", "..hhhhhh....", "..hhgghh....", ".hhhhgghh...", ".hhhhhhhh...",
			".hhhhgghh...", "hhhhhgghhh..", "hhhhhhhhhh.."],
	"cape": ["..hhhhhhhh..", ".hhhhhhhhhh.", ".hhhhhhhhhh.", ".hhhhgggghh.", ".hhhhhgghhh.",
			"hhhhhhgghhhh", "hhhhhhhhhhhh", "hh.hhhhhh.hh"],
	"boots": ["...hhh......", "...hhh......", "...hhh......", "...hhh......", "...hhhhhh...",
			"..hhhhhhhh..", "..gggggggg.."],
	"grimoire": [".hhhhhhhh...", ".hggggggh...", ".hgghhggh...", ".hggggggh...", ".hggghhgh...",
			".hggggggh...", ".hhhhhhhh...", ".hhhhhhhh..."],
}
const EMPTY_COLOR := Color(0.79, 0.72, 0.6, 0.35)

static var _glyph_cache := {}

## The tile itself: tap it to open the items of its slot.
var button := Button.new()
var slot := ""
## "" when empty.
var rarity := ""
## -1 when empty.
var plus := -1

var _glyph := TextureRect.new()
var _badge := Label.new()
var _empty_mark := Label.new()
var _caption := Label.new()
var _frame := StyleBoxFlat.new()


func _init(p_slot := "") -> void:
	slot = p_slot
	add_theme_constant_override(&"separation", 2)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.custom_minimum_size = Vector2(SIZE, SIZE)
	button.focus_mode = Control.FOCUS_NONE
	_frame.set_corner_radius_all(6)
	_frame.set_border_width_all(3)
	_frame.set_content_margin_all(0)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, _frame)
	button.add_theme_stylebox_override(&"pressed", _pressed_box())
	add_child(button)
	_glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_glyph.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(_glyph)
	_badge.theme_type_variation = &"SmallLabel"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.add_theme_color_override(&"font_color", UiPalette.GOLD)
	_badge.add_theme_color_override(&"font_outline_color", UiPalette.OUTLINE)
	_badge.add_theme_constant_override(&"outline_size", 4)
	_badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 4)
	_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	button.add_child(_badge)
	_empty_mark.text = "+"
	_empty_mark.theme_type_variation = &"SmallLabel"
	_empty_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_empty_mark.add_theme_color_override(&"font_color", UiPalette.TEXT_DIM)
	_empty_mark.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 5)
	_empty_mark.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	button.add_child(_empty_mark)
	_caption.theme_type_variation = &"SmallLabel"
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_caption)
	show_item(null)


## The colour of a rarity's frame (the ramp of the Storyteller shader).
static func rarity_color(of: String) -> Color:
	return ConteurSprite.PALETTES[of][1] if ConteurSprite.PALETTES.has(of) else UiPalette.MUTED


## `key` is "model:rarity:plus", or null for an empty slot.
func show_item(key: Variant) -> void:
	var parts: PackedStringArray = str(key).split(":") if key != null else PackedStringArray()
	var worn := parts.size() == 3 and ConteurSprite.PALETTES.has(parts[1])
	rarity = parts[1] if worn else ""
	plus = int(parts[2]) if worn else -1
	_caption.text = tr("gear.slot.%s" % slot)
	_frame.bg_color = UiPalette.BACKGROUND.lerp(rarity_color(rarity), 0.18) if worn \
			else UiPalette.PANEL
	_frame.border_color = rarity_color(rarity) if worn else UiPalette.MUTED
	_badge.visible = worn
	_badge.text = "+%d" % plus if worn else ""
	_empty_mark.visible = not worn
	var light: Color = ConteurSprite.PALETTES[rarity][2] if worn else EMPTY_COLOR
	var art: Texture2D = ItemIcon.art(parts[0], slot) if worn else null
	_glyph.texture = art if art != null else glyph_texture(slot, light)
	_glyph.material = ItemIcon.rarity_material(rarity) if art != null else null
	button.tooltip_text = ""


## True when the tile shows the item's own art, not the slot glyph.
func has_art() -> bool:
	return _glyph.material != null


func get_badge_text() -> String:
	return _badge.text if _badge.visible else ""


func is_empty() -> bool:
	return rarity == ""


func get_frame_color() -> Color:
	return _frame.border_color


func _pressed_box() -> StyleBoxFlat:
	var box := _frame.duplicate() as StyleBoxFlat
	box.bg_color = UiPalette.PANEL_LIGHT
	return box


## The slot's glyph in `light`, its main colour a step darker.
static func glyph_texture(of: String, light: Color) -> Texture2D:
	var cache_key := "%s:%s" % [of, light.to_html()]
	if _glyph_cache.has(cache_key):
		return _glyph_cache[cache_key]
	var rows: Array = GLYPHS[of]
	var image := Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
	var main := light.darkened(0.25)
	for y in rows.size():
		for x in 12:
			var cell: String = rows[y][x]
			if cell == "h":
				image.set_pixel(x, y + 1, main)
			elif cell == "g":
				image.set_pixel(x, y + 1, light)
	var texture := ImageTexture.create_from_image(image)
	_glyph_cache[cache_key] = texture
	return texture
