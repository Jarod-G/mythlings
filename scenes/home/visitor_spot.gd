class_name VisitorSpot
extends Button
## The visitor at the edge of the wood (#872, #982): the dark shape of a monster, pale outline and two
## blinking eyes, breathing on its shadow with a "?" over it, or the small thanks once it was caught.
## A tap asks for the letter. Display only.

const SIZE := Vector2(68, 106)
## The row of the feet: a short screen stands them just over the board (#982).
const FEET := 100.0
## The "?" plate, at the top right of the shape: no room over it on a short screen.
const PLATE := Vector2(44, 44)
const BODY := Color("2c2352")
const PALE := Color("d9dcff")
const SHADOW := Color(0.04, 0.02, 0.1, 0.45)
## The sprite at twice its size, like the team.
const SHAPE := 96.0
const BREATH_SECONDS := 3.2
const BREATH := 0.035
## Eyes closed for `BLINK_SECONDS` once in this time.
const BLINK_EVERY := 3.7
const BLINK_SECONDS := 0.16

var _open: Texture2D
var _closed: Texture2D
var _time := 0.0
var _shadow := Control.new()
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
	_shadow.mouse_filter = MOUSE_FILTER_IGNORE
	_shadow.draw.connect(_draw_shadow)
	add_child(_shadow)
	_shape.mouse_filter = MOUSE_FILTER_IGNORE
	_shape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shape.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_shape.position = Vector2((SIZE.x - SHAPE) / 2.0, SIZE.y - SHAPE)
	_shape.size = Vector2.ONE * SHAPE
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
	_open = shape_of(texture, true) if texture else null
	_closed = shape_of(texture, false) if texture else null
	_shape.texture = _open
	var factor := MonsterDisplay.scale_of(monster_id)
	_shape.size = Vector2.ONE * SHAPE * factor
	# The feet stay on the same row whatever the size.
	_shape.position = Vector2((SIZE.x - _shape.size.x) / 2.0,
			FEET - _shape.size.y * MonsterSprites.GROUND / MonsterSprites.FRAME_SIZE)
	_shape.pivot_offset = Vector2(_shape.size.x / 2.0,
			_shape.size.y * MonsterSprites.GROUND / MonsterSprites.FRAME_SIZE)
	_shape.scale = Vector2.ONE
	_mark.text = "?"
	_plate.custom_minimum_size = PLATE
	_plate.reset_size()
	_plate.position = Vector2(SIZE.x - 18.0, 0.0)
	_shadow.queue_redraw()
	_heart.hide()
	disabled = false
	show()


## The "merci" after a catch, with its heart, for a moment.
func show_thanks() -> void:
	_open = null
	_closed = null
	_shape.texture = null
	_shadow.queue_redraw()
	_mark.text = tr("ui.visitor.thanks")
	_plate.custom_minimum_size = Vector2.ZERO
	_plate.reset_size()
	_plate.position = Vector2((SIZE.x - _plate.size.x) / 2.0, SIZE.y - _plate.size.y)
	_heart.position = Vector2(SIZE.x / 2.0 - 7.0, _plate.position.y - 16.0)
	_heart.show()
	disabled = true
	show()


## `picture` as the visitor: one dark colour, a pale outline of one art pixel and, `open`, two eyes.
static func shape_of(picture: Texture2D, open: bool) -> Texture2D:
	var source := picture.get_image()
	var size := source.get_size()
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var solid := func(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < size.x and y < size.y and source.get_pixel(x, y).a > 0.5
	for y in size.y:
		for x in size.x:
			if solid.call(x, y):
				image.set_pixel(x, y, BODY)
			elif solid.call(x - 1, y) or solid.call(x + 1, y) or solid.call(x, y - 1) \
					or solid.call(x, y + 1):
				image.set_pixel(x, y, PALE)
	if open:
		var used := source.get_used_rect()
		var row := used.position.y + int(used.size.y * 0.36)
		var columns := range(size.x).filter(func(x: int) -> bool: return solid.call(x, row))
		if not columns.is_empty():
			var centre: int = (columns.front() + columns.back()) / 2
			var apart := clampi((columns.back() - columns.front()) / 5, 2, 5)
			for x: int in [centre - apart, centre + apart - 1]:
				image.fill_rect(Rect2i(x, row, 2, 2), PALE)
	return ImageTexture.create_from_image(image)


func _process(delta: float) -> void:
	if _open == null or not is_visible_in_tree():
		return
	if Motion.is_reduced():
		_shape.scale = Vector2.ONE
		_shape.texture = _open
		return
	_time += delta
	var breath := sin(_time * TAU / BREATH_SECONDS) * BREATH
	_shape.scale = Vector2(1.0 - breath / 2.0, 1.0 + breath)
	_shape.texture = _closed if fmod(_time, BLINK_EVERY) > BLINK_EVERY - BLINK_SECONDS else _open


func _draw_shadow() -> void:
	if _open == null:
		return
	var feet := _shape.position + _shape.pivot_offset
	_shadow.draw_set_transform(feet, 0.0, Vector2(1.0, 0.28))
	_shadow.draw_circle(Vector2.ZERO, _open.get_image().get_used_rect().size.x
			* _shape.size.x / _open.get_width() / 2.0 + 4.0, SHADOW)


func _draw_heart() -> void:
	var pixel := HomePetting.PIXEL
	for y in HomePetting.HEART.size():
		for x in HomePetting.HEART[y].length():
			if HomePetting.HEART[y][x] == "1":
				_heart.draw_rect(Rect2(Vector2(x, y) * pixel, Vector2(pixel, pixel)),
						HomePetting.HEART_COLOR)


func get_mark_text() -> String:
	return _mark.text if visible else ""
