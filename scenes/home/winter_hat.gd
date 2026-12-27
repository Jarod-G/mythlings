class_name WinterHat
extends Node2D
## A tiny red and white winter hat (E10-70) on top of a monster's visible pixels, a child of its
## sprite so it follows the bob and the lunges. Display only.

## How far the brim sits below the top pixel of the head.
const OVERLAP := 2.0
const RED := Color("a22633")
const RED_LIGHT := Color("e43b44")
const WHITE := Color("f4ecd0")

var _offset := Vector2.ZERO
var _tops := {}  # frame index -> where the hat sits


func _init(offset: Vector2) -> void:
	_offset = offset


func _ready() -> void:
	var sprite := get_parent() as AnimatedSprite2D
	sprite.frame_changed.connect(_follow)
	_follow()


## The middle of the top row of the visible pixels, in the sprite's centred coordinates.
func _follow() -> void:
	var sprite := get_parent() as AnimatedSprite2D
	# Taken off, not yet freed: the sprite still calls.
	if sprite == null:
		return
	var frame := sprite.frame
	if not _tops.has(frame):
		var image := sprite.sprite_frames.get_frame_texture(sprite.animation, frame).get_image()
		var used := image.get_used_rect()
		_tops[frame] = Vector2(used.position.x + used.size.x / 2.0, used.position.y) \
				- Vector2(image.get_size()) / 2.0
	position = _tops[frame].round() + Vector2(0, OVERLAP) + _offset


## The origin is the middle of the brim, on the head.
func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(-7, 0), Vector2(7, 0), Vector2(3, -6),
			Vector2(8, -9), Vector2(-1, -10)]), RED)
	draw_line(Vector2(-4, -2), Vector2(0, -8), RED_LIGHT, 2.0)
	draw_rect(Rect2(-8, -1, 16, 3), WHITE)
	draw_circle(Vector2(9, -8), 2.5, WHITE)
