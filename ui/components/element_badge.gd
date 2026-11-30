@tool
class_name ElementBadge
extends Control
## The icon of an element (E10-10): a round soft badge with one symbol, drawn by
## `tools/icons/build_icons.gd`. Never color alone (GDD §8): the symbol carries the element too.
## Display only.

## The 16 px icons of contract C2, and the same drawn at other sizes.
const ICON_PATH := "res://assets/sprites/icon_element_%s.png"
const SIZED_ICON_PATH := "res://assets/sprites/icon_element_%s_%d.png"
const SIZES: Array[int] = [16, 24, 32]
## An icon is not blown up further: its pixels would read as blocks.
const MAX_SCALE := 3

@export var element_id := "":
	set(value):
		element_id = value
		_drawn = null
		queue_redraw()


## Kept while shown: the renderer does not hold the textures it draws.
var _drawn: Texture2D


func _init() -> void:
	custom_minimum_size = Vector2(48, 48)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## The largest icon, at a whole scale so that its pixels stay square.
func _draw() -> void:
	var fitted := fit(minf(size.x, size.y))
	_drawn = icon(element_id, fitted.x)
	if _drawn == null:
		return
	var side := Vector2.ONE * fitted.x * fitted.y
	draw_texture_rect(_drawn, Rect2(((size - side) / 2.0).floor(), side), false)


## The (icon size, whole scale) that fills the most of `side` pixels, at least 16 px; the larger
## drawing wins a tie.
static func fit(side: float) -> Vector2i:
	var best := Vector2i(SIZES[0], 1)
	for base in SIZES:
		var scale_by := mini(floori(side / base), MAX_SCALE)
		if scale_by >= 1 and base * scale_by >= best.x * best.y:
			best = Vector2i(base, scale_by)
	return best


## The icon of an element at one of SIZES, null for an unknown one.
static func icon(id: String, icon_size := 16) -> Texture2D:
	var path := ICON_PATH % id if icon_size == SIZES[0] else SIZED_ICON_PATH % [id, icon_size]
	return load(path) if ResourceLoader.exists(path) else null


## The element's icon for the bottom left corner of a sprite, so that the element of a monster
## stays readable without its badge.
static func make_corner_icon(id: String) -> TextureRect:
	var corner := TextureRect.new()
	corner.texture = icon(id)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE)
	return corner
