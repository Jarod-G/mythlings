class_name CampEntry
extends Button
## One plate of the Home menu (#857, #965): a dark plate with its icon over its name, its badge
## inside it. Display only.

const ICON := 32


func _init() -> void:
	theme_type_variation = &"CampButton"
	focus_mode = Control.FOCUS_NONE
	clip_text = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	expand_icon = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_constant_override(&"icon_max_width", ICON)
	add_theme_font_size_override(&"font_size", 13)
	add_theme_constant_override(&"h_separation", 0)
	size = HomeScreen.PLATE


## The wood's side margins leave no room for "Courrier" on a narrow plate.
func _ready() -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box: StyleBox = get_theme_stylebox(state).duplicate()
		box.content_margin_left = 2.0
		box.content_margin_right = 2.0
		add_theme_stylebox_override(state, box)


## The picture of the place, over its name.
func set_picture(texture: Texture2D) -> void:
	set_meta(&"picture", texture)
	icon = texture


func put(at: Vector2) -> void:
	position = at
	size = HomeScreen.PLATE


## `icon_texture` replaces the picture (a lock), null brings it back.
func set_caption(caption: String, icon_texture: Texture2D = null) -> void:
	text = caption
	icon = icon_texture if icon_texture else get_meta(&"picture", null)


func get_caption() -> String:
	return text


## The plate itself, where a tutorial or a decoration points.
func get_tag() -> Button:
	return self


## `badge` in the top right corner of the plate.
func pin_badge(badge: Control) -> void:
	badge.set_anchors_preset(PRESET_TOP_RIGHT)
	badge.offset_left = -26.0
	badge.offset_right = -2.0
	badge.offset_top = 2.0
	add_child(badge)
