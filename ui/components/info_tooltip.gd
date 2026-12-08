class_name InfoTooltip
extends ColorRect
## One glossary entry (E10-6) in a dark panel over the whole screen: title and short text, closed by
## a tap anywhere, Esc or Android back (the owner calls `close_open`). Only one is open at a time.

const MARGIN := 16
## Every action button has this width, so that a row of them lines up.
const ACTION_WIDTH := 132.0

static var _open: InfoTooltip

var _title := Label.new()
var _text := Label.new()
var _panel := PanelContainer.new()
var _actions := HBoxContainer.new()


## Shows the entry of `term` over the screen holding `from`.
static func show_term(from: Control, term: String) -> InfoTooltip:
	return show_text(from, from.tr(Glossary.title_key(term)), from.tr(Glossary.text_key(term)))


## A title and a text of the caller's, shown the same way.
static func show_text(from: Control, title: String, text: String) -> InfoTooltip:
	close_open()
	var root: Control = from
	while root.get_parent() is Control:
		root = root.get_parent()
	var tooltip := InfoTooltip.new()
	root.add_child(tooltip)
	tooltip._title.text = title
	tooltip._text.text = text
	_open = tooltip
	return tooltip


static func is_open() -> bool:
	return is_instance_valid(_open) and _open.is_inside_tree()


## Closes the open tooltip. False when there was none.
static func close_open() -> bool:
	if not is_instance_valid(_open) or not _open.is_inside_tree():
		_open = null
		return false
	_open.get_parent().remove_child(_open)
	_open.queue_free()
	_open = null
	return true


func _init() -> void:
	color = Color(0, 0, 0, 0.7)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_panel.offset_left = MARGIN
	_panel.offset_right = -MARGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 12)
	_title.theme_type_variation = &"TitleLabel"
	for label: Label in [_title, _text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(label)
	_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	_actions.add_theme_constant_override(&"separation", 8)
	_actions.hide()
	box.add_child(_actions)
	_panel.add_child(box)
	add_child(_panel)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed:
		accept_event()
		close_open()


## A button under the text: a tap closes the tooltip, then runs `action`.
func add_action(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(ACTION_WIDTH, 48)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void:
		close_open()
		action.call())
	_actions.add_child(button)
	_actions.show()
	_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	return button


func get_actions() -> Array[Node]:
	return _actions.get_children()


func get_title_text() -> String:
	return _title.text


func get_body_text() -> String:
	return _text.text


func get_panel() -> PanelContainer:
	return _panel
