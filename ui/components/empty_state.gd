class_name EmptyState
extends VBoxContainer
## What a list shows when it has nothing (E11-4): an icon, one line and the way out. Display only.

signal action_requested

const ICON_SIZE := 48
const BUTTON_SIZE := Vector2(160, 48)

var _label := Label.new()
var _button := Button.new()


func _init(icon_id: String, text: String, action: String) -> void:
	alignment = ALIGNMENT_CENTER
	add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture(icon_id, 16)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_horizontal = SIZE_SHRINK_CENTER
	add_child(icon)
	_label.text = text
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_label)
	_button.text = action
	_button.visible = action != ""
	_button.custom_minimum_size = BUTTON_SIZE
	_button.size_flags_horizontal = SIZE_SHRINK_CENTER
	_button.pressed.connect(func() -> void: action_requested.emit())
	add_child(_button)


func get_text() -> String:
	return tr(_label.text)


func get_button() -> Button:
	return _button
