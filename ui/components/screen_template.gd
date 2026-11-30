class_name ScreenTemplate
extends RefCounted
## The layout every menu shares (E11-3): the same margins on the 8 px grid, a header row (back,
## centred title, room for the "?" of the book), the content, and the screen's one primary button
## last, just above the navigation bar. It arranges the nodes a screen already has. Display only.

const MARGIN := 8.0
const SPACING := 8
## The back button, and the room kept for the "?" on the other side.
const SIDE := Vector2(48, 48)
const BACK_TEXT := "‹"
const BACK_FONT_SIZE := 28
const HEADER_NAME := "Header"


## Dresses a full screen: `layout` fills it, `title` and `back` go to its header.
static func apply(layout: VBoxContainer, title: Control, back: Button = null) -> void:
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = MARGIN
	layout.offset_top = MARGIN
	layout.offset_right = -MARGIN
	layout.offset_bottom = -MARGIN
	layout.add_theme_constant_override("separation", SPACING)
	add_header(layout, title, back)


## Puts the header on top of `box`, for the windows laid out by their own panel. `right` takes
## the place of the room kept for the "?".
static func add_header(box: BoxContainer, title: Control, back: Button = null,
		right: Control = null) -> void:
	var row := HBoxContainer.new()
	row.name = HEADER_NAME
	row.add_theme_constant_override("separation", SPACING)
	box.add_child(row)
	box.move_child(row, 0)
	if back:
		_dress_back(back)
		_move(back, row)
	else:
		row.add_child(_spacer())
	_move(title, row)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if title is Label:
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.clip_text = false
	if right:
		_move(right, row)
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	else:
		row.add_child(_spacer())


## Keeps `buttons`, of which at most one shows, under everything else.
static func pin_primary(layout: BoxContainer, buttons: Array) -> void:
	for button: Button in buttons:
		button.theme_type_variation = &"PrimaryButton"
		_move(button, layout)
		layout.move_child(button, -1)


## The header row of `box`, or null.
static func get_header(box: Node) -> HBoxContainer:
	return box.get_node_or_null(HEADER_NAME)


## Moves `node` last into `parent`, keeping the scene that owns it (for "%Name" lookups).
static func _move(node: Node, parent: Node) -> void:
	if node.get_parent() == null:
		parent.add_child(node)
	elif node.get_parent() != parent:
		node.reparent(parent, false)


static func _dress_back(back: Button) -> void:
	back.text = BACK_TEXT
	back.add_theme_font_size_override("font_size", BACK_FONT_SIZE)
	back.icon = null
	back.theme_type_variation = &""
	back.custom_minimum_size = SIDE
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.tooltip_text = back.tr("ui.campaign.back")


static func _spacer() -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = SIDE
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer
