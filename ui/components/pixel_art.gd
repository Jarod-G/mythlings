class_name PixelArt
extends Control
## A gear item's art, trimmed to its pixels and drawn centred at a whole scale, so it stays crisp.
## It may overflow its box (a hood peeking over a card). Display only.

static var _trimmed := {}

var texture: Texture2D
var zoom := 2.0


func _init(p_zoom := 2.0, height := 0.0) -> void:
	zoom = p_zoom
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = Vector2(32.0 * zoom if height == 0.0 else height, height)


## The item `key` ("model:rarity:plus"), in the colours of its rarity; "" empties it.
func show_item(slot: String, key: String) -> void:
	texture = null
	material = null
	var parts := key.split(":")
	if parts.size() == 3:
		var art := ItemIcon.art(parts[0], slot)
		if art != null:
			texture = trim(art)
			material = ItemIcon.rarity_material(parts[1])
		else:
			texture = GearTile.glyph_texture(slot, ConteurSprite.PALETTES["common"][2])
	queue_redraw()


## The largest whole scale, up to `zoom`, at which the art stays inside `box` px of height.
func fit(box: float) -> void:
	if texture:
		zoom = clampf(floorf(box / texture.get_height()), 1.0, zoom)
		queue_redraw()


static func trim(source: Texture2D) -> Texture2D:
	if not _trimmed.has(source):
		var used := source.get_image().get_used_rect()
		var atlas := AtlasTexture.new()
		atlas.atlas = source
		atlas.region = Rect2(used)
		_trimmed[source] = atlas
	return _trimmed[source]


func _draw() -> void:
	if texture:
		var drawn := texture.get_size() * zoom
		draw_texture_rect(texture, Rect2(((size - drawn) / 2.0).round(), drawn), false)
