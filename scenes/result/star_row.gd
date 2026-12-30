class_name StarRow
extends Control
## The three stars of a campaign win (E10-17), the earned ones popping in one by one. Display only.

const STARS := 3
const RADIUS := 18.0
## The 24 px art, drawn at twice its size.
const ART_SIDE := 48.0
const SPACING := 52.0

## Held here: a picture loaded inside `_draw` is freed before the frame is shown (white squares).
var _off := UiIcons.texture("star_off", 24)
var _on := UiIcons.texture("currency_awakening_shards", 24)
## Stars earned.
var earned := 0
## Share of the reveal done, 0 to 1.
var progress := 1.0:
	set(value):
		progress = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(SPACING * STARS, RADIUS * 2.0 + 8.0)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _draw() -> void:
	for i in STARS:
		var center := Vector2(size.x / 2.0 + (i - 1) * SPACING, size.y / 2.0)
		_star(center, 1.0, _off)
		# Each earned star takes its own part of the reveal.
		var share := clampf(progress * earned - i, 0.0, 1.0)
		if i < earned and share > 0.0:
			# Overshoots, then settles.
			_star(center, share + 0.35 * sin(share * PI), _on)


func _star(center: Vector2, zoom: float, picture: Texture2D) -> void:
	var side := Vector2.ONE * ART_SIDE * zoom
	draw_texture_rect(picture, Rect2(center - side / 2.0, side), false)
