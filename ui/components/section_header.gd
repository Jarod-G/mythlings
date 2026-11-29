class_name SectionHeader
extends HBoxContainer
## The title of a section, between two thin candle-gold lines (E10-1).

var _label := Label.new()


func _init(title_key := "") -> void:
	add_theme_constant_override(&"separation", 8)
	_label.theme_type_variation = &"SectionLabel"
	for i in 2:
		var line := HSeparator.new()
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(line)
		if i == 0:
			add_child(_label)
	_label.text = title_key


func set_title(text: String) -> void:
	_label.text = text


func get_title() -> String:
	return _label.text
