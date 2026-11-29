class_name LabelValueRow
extends HBoxContainer
## A line of a window (E10-11): the name in a dark cell, then its value, which takes the rest. The
## value is any control: a label, or a button when it can be changed.

const LABEL_WIDTH := 88

var _label := Label.new()


func _init() -> void:
	add_theme_constant_override(&"separation", 4)
	var cell := PanelContainer.new()
	cell.theme_type_variation = &"LabelCell"
	cell.custom_minimum_size = Vector2(LABEL_WIDTH, 48)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cell.add_child(_label)
	add_child(cell)


## Names the row and puts `value` in it (moved here if it has a parent).
func setup(label: String, value: Control) -> void:
	_label.text = label
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if value.get_parent():
		value.reparent(self)
	else:
		add_child(value)


func get_label_text() -> String:
	return _label.text
