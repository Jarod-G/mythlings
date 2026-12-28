class_name VisitorSpot
extends Button
## The visitor at the edge of the wood (#872): the pale shape of a monster with a "?" over it, or
## the small thanks once it was caught. A tap asks for the letter. Display only.

const SIZE := Vector2(68, 140)
## The "?" plate, and the room between it and the head of the shape.
const PLATE := Vector2(44, 44)
const GAP := 2.0
## Turns the grey silhouette into a pale one.
const PALE := Color(2.0, 2.1, 2.3, 0.92)
## The sprite at twice its size, like the team.
const SHAPE := 96.0

var _shape := TextureRect.new()
var _mark := Label.new()
var _plate := PanelContainer.new()
var _heart := Control.new()


func _init() -> void:
	flat = true
	focus_mode = FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size = SIZE
	size = SIZE
	_shape.mouse_filter = MOUSE_FILTER_IGNORE
	_shape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shape.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_shape.position = Vector2((SIZE.x - SHAPE) / 2.0, SIZE.y - SHAPE)
	_shape.size = Vector2.ONE * SHAPE
	_shape.self_modulate = PALE
	add_child(_shape)
	_plate.theme_type_variation = &"TightCard"
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	_mark.text = "?"
	_mark.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plate.add_child(_mark)
	add_child(_plate)
	_heart.mouse_filter = MOUSE_FILTER_IGNORE
	_heart.draw.connect(_draw_heart)
	add_child(_heart)
	hide()


func show_shape(monster_id: String) -> void:
	var texture := MonsterSprites.portrait_texture(monster_id)
	_shape.texture = MonsterPortrait.silhouette_of(texture) if texture else null
	_mark.text = "?"
	_plate.custom_minimum_size = PLATE
	_plate.reset_size()
	# Just above the head: the strip has room over the monster.
	var head := 0.0
	if texture:
		head = texture.get_image().get_used_rect().position.y * SHAPE / texture.get_height()
	_plate.position = Vector2((SIZE.x - _plate.size.x) / 2.0,
			maxf(_shape.position.y + head - _plate.size.y - GAP, 0.0))
	_heart.hide()
	disabled = false
	show()


## The "merci" after a catch, with its heart, for a moment.
func show_thanks() -> void:
	_shape.texture = null
	_mark.text = tr("ui.visitor.thanks")
	_plate.custom_minimum_size = Vector2.ZERO
	_plate.reset_size()
	_plate.position = Vector2((SIZE.x - _plate.size.x) / 2.0, SIZE.y - _plate.size.y)
	_heart.position = Vector2(SIZE.x / 2.0 - 7.0, _plate.position.y - 16.0)
	_heart.show()
	disabled = true
	show()


func _draw_heart() -> void:
	var pixel := HomePetting.PIXEL
	for y in HomePetting.HEART.size():
		for x in HomePetting.HEART[y].length():
			if HomePetting.HEART[y][x] == "1":
				_heart.draw_rect(Rect2(Vector2(x, y) * pixel, Vector2(pixel, pixel)),
						HomePetting.HEART_COLOR)


func get_mark_text() -> String:
	return _mark.text if visible else ""
