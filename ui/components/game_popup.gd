class_name GamePopup
extends ColorRect
## The one dialog (E11-4): a card over a dim layer with a title, its content and at most two
## buttons, stacked. It sits in the middle, or at the top (a keyboard comes under it) or at the
## bottom (under the thumb). Display only.

enum Place {CENTER, TOP, BOTTOM}

const DIM := Color(0, 0, 0, 0.8)
const MAX_BUTTONS := 2
const BUTTON_SIZE := Vector2(200, 48)
const PRIMARY_HEIGHT := 56
## From the sides, and from the edge a top or bottom card holds on to.
const MARGIN := 16
const TOP_MARGIN := 48

var _card := PanelContainer.new()
var _title := Label.new()
var _content := VBoxContainer.new()
var _buttons := VBoxContainer.new()


func _init(place := Place.CENTER) -> void:
	color = DIM
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_title.theme_type_variation = &"TitleLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	_content.add_theme_constant_override("separation", 12)
	column.add_child(_content)
	_buttons.add_theme_constant_override("separation", 8)
	column.add_child(_buttons)
	_card.add_child(column)
	add_child(_card)
	_card.anchor_left = 0.0
	_card.anchor_right = 1.0
	_card.offset_left = MARGIN
	_card.offset_right = -MARGIN
	var edge: float = {Place.CENTER: 0.5, Place.TOP: 0.0, Place.BOTTOM: 1.0}[place]
	_card.anchor_top = edge
	_card.anchor_bottom = edge
	var offset: int = {Place.CENTER: 0, Place.TOP: TOP_MARGIN, Place.BOTTOM: -MARGIN}[place]
	_card.offset_top = offset
	_card.offset_bottom = offset
	# Its height is its content's, grown away from the edge it holds on to.
	_card.grow_vertical = {Place.CENTER: GROW_DIRECTION_BOTH, Place.TOP: GROW_DIRECTION_END,
			Place.BOTTOM: GROW_DIRECTION_BEGIN}[place]


## The card of something read, like a letter: parchment and dark ink.
func use_parchment() -> void:
	_card.theme_type_variation = &"ParchmentCard"
	_title.add_theme_color_override(&"font_color", UiThemeBuilder.INK)
	_title.add_theme_constant_override(&"outline_size", 0)


func set_title(text: String) -> void:
	_title.text = text


func get_title_text() -> String:
	return _title.text


## Under the title, in the order given.
func add_content(control: Control) -> void:
	_content.add_child(control)


## A new button under the others; null beyond MAX_BUTTONS.
func add_button(text: String, primary := false) -> Button:
	if _buttons.get_child_count() >= MAX_BUTTONS:
		push_error("popup: at most %d buttons" % MAX_BUTTONS)
		return null
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(BUTTON_SIZE.x, PRIMARY_HEIGHT if primary else BUTTON_SIZE.y)
	button.size_flags_horizontal = SIZE_SHRINK_CENTER
	if primary:
		button.theme_type_variation = &"PrimaryButton"
	_buttons.add_child(button)
	return button


func clear_buttons() -> void:
	for child in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()


func get_button(index: int) -> Button:
	return _buttons.get_child(index)


## A centred, wrapped line for the content.
static func make_line(variation := &"") -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
