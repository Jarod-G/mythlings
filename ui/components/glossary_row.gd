class_name GlossaryRow
extends SideScroll
## One line of InfoButtons, scrolled sideways when they do not fit (E10-6).

var _box := HBoxContainer.new()
var _buttons := {}  # term -> InfoButton


func _init() -> void:
	super()
	custom_minimum_size = Vector2(0, InfoButton.MIN_SIZE.y)
	_box.add_theme_constant_override(&"separation", 8)
	add_child(_box)


## Shows a button per known term of `terms`, each once, in that order.
func show_terms(terms: Array) -> void:
	for button: InfoButton in _buttons.values():
		_box.remove_child(button)
		button.queue_free()
	_buttons.clear()
	for term: String in terms:
		if term in Glossary.TERMS and not _buttons.has(term):
			_buttons[term] = InfoButton.new(term)
			# Lets a drag scroll the line.
			_buttons[term].mouse_filter = Control.MOUSE_FILTER_PASS
			_box.add_child(_buttons[term])


func get_terms() -> Array:
	return _buttons.keys()


func get_button(term: String) -> InfoButton:
	return _buttons.get(term)
