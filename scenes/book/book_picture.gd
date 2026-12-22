class_name BookPicture
extends Control
## The small picture at the top of a page of the Book (#774): a piece of an ambiance background
## with a few monsters standing in front, or nothing but the dark behind a drawing. Display only.

const ART_PATH := "res://assets/sprites/ambiance/%s.png"
const ART_SCALE := 2.0
const HEIGHT := 150.0
const MONSTER_SIDE := Vector2(96, 96)

## Kept: a texture drawn must stay alive, or the canvas shows a white square.
var _art: Texture2D
var _art_id := ""
var _monsters := HBoxContainer.new()


func _init() -> void:
	clip_contents = true
	custom_minimum_size.y = HEIGHT
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_monsters.alignment = BoxContainer.ALIGNMENT_CENTER
	_monsters.add_theme_constant_override("separation", 12)
	_monsters.mouse_filter = MOUSE_FILTER_IGNORE
	_monsters.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_monsters.offset_top = -MONSTER_SIDE.y - 8.0
	_monsters.offset_bottom = -8.0
	add_child(_monsters)


## `art_id` is an ambiance picture ("" for none); `monsters` are MonsterDef.
func show_picture(art_id: String, monsters: Array) -> void:
	_art_id = art_id
	_art = load(ART_PATH % art_id) if art_id != "" else null
	for child in _monsters.get_children():
		_monsters.remove_child(child)
		child.queue_free()
	for monster: MonsterDef in monsters:
		var portrait := MonsterPortrait.new()
		portrait.usual_colours = true
		portrait.custom_minimum_size = MONSTER_SIDE
		portrait.mouse_filter = MOUSE_FILTER_IGNORE
		_monsters.add_child(portrait)
		portrait.show_monster(monster.id, monster.element, true)
	queue_redraw()


func get_art_id() -> String:
	return _art_id


func get_monster_count() -> int:
	return _monsters.get_child_count()


func _draw() -> void:
	if _art == null:
		return
	# The middle of the picture, at twice its size.
	var full := _art.get_size() * ART_SCALE
	draw_texture_rect(_art, Rect2(((size - full) / 2.0).round(), full), false)
