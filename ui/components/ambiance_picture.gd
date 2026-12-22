class_name AmbiancePicture
extends Control
## A 180x320 ambiance picture drawn at 2x, centred. The interface is taller or wider than 360x640
## on most phones and tablets: the sides and the bottom carry on in mirror, so the pixels stay
## whole and everything placed on the picture stays where it is.

const SCALE := 2.0
## Picture rows mirrored down under its bottom edge.
const STRIP := 32.0

var picture: Texture2D


func _init(texture: Texture2D = null) -> void:
	picture = texture
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	if picture:
		cover(self, picture, Vector2(roundf((size.x - picture.get_width() * SCALE) / 2.0), 0.0), size)


## Draws `texture` with its top left at `origin`, covering the whole of `area`.
static func cover(canvas: CanvasItem, texture: Texture2D, origin: Vector2, area: Vector2,
		zoom := SCALE) -> void:
	for tile: Array in tiles(texture.get_size(), origin, area, zoom):
		canvas.draw_texture_rect_region(texture, tile[0], tile[1])


## [destination, source] pairs; a negative destination size mirrors that side.
static func tiles(source: Vector2, origin: Vector2, area: Vector2,
		zoom := SCALE) -> Array[Array]:
	var full := source * zoom
	# Rows from the top: the picture, then its last strip back and forth.
	var rows: Array[Array] = [[origin.y, full.y, Rect2(0, 0, source.x, source.y)]]
	var y := origin.y + full.y
	var mirrored := true
	while y < area.y:
		var height := STRIP * zoom
		rows.append([y, -height if mirrored else height,
				Rect2(0, source.y - STRIP, source.x, STRIP)])
		y += height
		mirrored = not mirrored
	var result: Array[Array] = []
	var first := -ceili(maxf(origin.x, 0.0) / full.x)
	var column := first
	while origin.x + column * full.x < area.x:
		var width := -full.x if absi(column) % 2 == 1 else full.x
		for row: Array in rows:
			var from: Rect2 = row[2]
			result.append([Rect2(origin.x + column * full.x, row[0], width, row[1]),
					Rect2(from.position.x, from.position.y, from.size.x, from.size.y)])
		column += 1
	return result
