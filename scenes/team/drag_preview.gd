class_name DragPreview
extends Control
## What follows the finger while a monster is dragged on the team screen (E10-30): its large
## portrait, see-through, over a soft shadow, wholly above the touch point so the finger never hides
## it. This control sits at the touch point. Display only.

const SIZE := MonsterPortrait.LARGE
## Room between the bottom of the picture and the finger.
const GAP := 16.0
const OPACITY := 0.8
const SHADOW := Color(0, 0, 0, 0.35)
const SHADOW_RADIUS := 30.0
## Height of the shadow over its width.
const SHADOW_FLAT := 0.3

var portrait := MonsterPortrait.new()


func _init(monster_id: String, element_id: String) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	portrait.size = SIZE
	portrait.position = Vector2(-SIZE.x / 2.0, -SIZE.y - GAP)
	portrait.modulate.a = OPACITY
	portrait.show_monster(monster_id, element_id, true)
	add_child(portrait)


## The shadow, at the feet of the picture.
func _draw() -> void:
	draw_set_transform(Vector2(0, -GAP), 0.0, Vector2(1.0, SHADOW_FLAT))
	draw_circle(Vector2.ZERO, SHADOW_RADIUS, SHADOW)
