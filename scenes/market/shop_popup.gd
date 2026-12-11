class_name ShopPopup
extends GamePopup
## The dialog of the catch-up shop (E10-63): a body that may carry currency icons, optional content
## (the target choices) and buttons. A tap on the dim layer closes it. Display only.

signal closed

var _body := CostLabel.new()
var _holder := VBoxContainer.new()
## The buttons in the order they were asked for, whatever their place.
var _asked: Array[Button] = []


func _init() -> void:
	super()
	hide()
	add_content(_body)
	add_content(_holder)


## Opens the popup. `buttons` is [{text, call}] (a button closes the popup, then calls); `content`
## (or null) goes between the body and the buttons.
func open(title: String, body: String, buttons: Array, content: Control = null) -> void:
	set_title(title)
	_body.show_cost(body)
	_body.visible = body != ""
	for child in _holder.get_children():
		_holder.remove_child(child)
		child.queue_free()
	if content:
		_holder.add_child(content)
	clear_buttons()
	_asked.clear()
	for entry: Dictionary in buttons:
		var action: Callable = entry.get("call", Callable())
		var button := add_button(entry["text"], action.is_valid())
		_asked.append(button)
		# The main action goes on top, as in every dialog.
		if action.is_valid():
			button.get_parent().move_child(button, 0)
		button.pressed.connect(func() -> void:
			close()
			if action.is_valid():
				action.call())
	show()


func close() -> void:
	if visible:
		hide()
		closed.emit()


func get_body_text() -> String:
	return _body.get_plain()


## The button of entry `index` of `open`.
func get_button(index: int) -> Button:
	return _asked[index]


func get_content() -> Control:
	return _holder.get_child(0) if _holder.get_child_count() > 0 else null


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		close()
