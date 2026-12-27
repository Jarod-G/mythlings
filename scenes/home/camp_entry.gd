class_name CampEntry
extends Button
## One entry of the Home menu (#857): an object of the camp with its wood tag under or over it, one
## touch area for both. The object is drawn by `HomeBackdrop`; this draws the tag and its badge.
## Display only.

const TAG_HEIGHT := 44.0

var _object := Rect2()
var _tag_rect := Rect2()
var _tag := Button.new()


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_tag.theme_type_variation = &"CampButton"
	_tag.mouse_filter = MOUSE_FILTER_IGNORE
	_tag.focus_mode = Control.FOCUS_NONE
	_tag.clip_text = true
	add_child(_tag)
	# The wood gives under the finger with the whole area.
	button_down.connect(func() -> void:
		_tag.add_theme_stylebox_override(&"normal", _tag.get_theme_stylebox(&"pressed")))
	button_up.connect(func() -> void: _tag.remove_theme_stylebox_override(&"normal"))


## `object` and `tag` in the picture's screen pixels.
func set_places(object: Rect2, tag: Rect2) -> void:
	_object = object
	_tag_rect = tag
	move_to(Vector2.ZERO)


## The picture starts at `origin`.
func move_to(origin: Vector2) -> void:
	var area := _object.merge(_tag_rect)
	position = area.position + origin
	size = area.size
	_tag.position = _tag_rect.position - area.position
	_tag.size = _tag_rect.size
	queue_redraw()


func set_caption(text: String, icon_texture: Texture2D = null) -> void:
	_tag.text = text
	_tag.icon = icon_texture


func get_caption() -> String:
	return _tag.text


func get_tag() -> Button:
	return _tag


## The object's part of the area, in local coordinates.
func object_rect() -> Rect2:
	return Rect2(_object.position - _object.merge(_tag_rect).position, _object.size)


## `badge` on the top right corner of the tag.
func pin_badge(badge: Control) -> void:
	badge.set_anchors_preset(PRESET_TOP_RIGHT)
	badge.offset_left = -16.0
	badge.offset_top = -8.0
	_tag.add_child(badge)
