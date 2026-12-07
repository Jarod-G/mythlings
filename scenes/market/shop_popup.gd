class_name ShopPopup
extends ColorRect
## A card over a dim layer, for the catch-up shop (E10-63): a title, a body that may carry currency
## icons, optional content (the target choices) and buttons. A tap on the dim layer closes it.
## Display only.

signal closed

var _title := Label.new()
var _body := CostLabel.new()
var _content := VBoxContainer.new()
var _buttons := HBoxContainer.new()


func _init() -> void:
	color = Color(0, 0, 0, 0.6)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	hide()
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.custom_minimum_size = Vector2(296, 0)
	card.set_anchors_and_offsets_preset(PRESET_CENTER)
	card.grow_horizontal = GROW_DIRECTION_BOTH
	card.grow_vertical = GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	card.add_child(column)
	_title.theme_type_variation = &"SectionLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_title)
	column.add_child(_body)
	column.add_child(_content)
	_buttons.add_theme_constant_override(&"separation", 8)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(_buttons)
	add_child(card)


## Opens the popup. `buttons` is [{text, call}] (a button closes the popup, then calls); `content`
## (or null) goes between the body and the buttons.
func open(title: String, body: String, buttons: Array, content: Control = null) -> void:
	_title.text = title
	_body.show_cost(body)
	_body.visible = body != ""
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	if content:
		_content.add_child(content)
	for child in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
	for entry: Dictionary in buttons:
		var button := Button.new()
		button.text = entry["text"]
		button.custom_minimum_size = Vector2(112, 48)
		var action: Callable = entry.get("call", Callable())
		button.pressed.connect(func() -> void:
			close()
			if action.is_valid():
				action.call())
		_buttons.add_child(button)
	show()


func close() -> void:
	if visible:
		hide()
		closed.emit()


func get_title_text() -> String:
	return _title.text


func get_body_text() -> String:
	return _body.get_plain()


func get_button(index: int) -> Button:
	return _buttons.get_child(index)


func get_content() -> Control:
	return _content.get_child(0) if _content.get_child_count() > 0 else null


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		close()
