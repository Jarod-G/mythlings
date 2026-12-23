class_name LinkCard
extends PanelContainer
## The card under the placement grid (#874): an active hidden link with what it gives, or, for two
## linked monsters apart, a hint that names neither the link nor its effect. Display only.

var _title := Label.new()
var _kind := Label.new()
var _lines := VBoxContainer.new()


func _init() -> void:
	theme_type_variation = &"Card"
	mouse_filter = MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 2)
	add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	_title.theme_type_variation = &"SectionLabel"
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.clip_text = true
	head.add_child(_title)
	_kind.theme_type_variation = &"SmallLabel"
	head.add_child(_kind)
	_lines.add_theme_constant_override(&"separation", 0)
	box.add_child(_lines)


## `effect` is `TeamInsight.link_effect`.
func show_link(id: String, effect: Dictionary) -> void:
	_title.text = tr("link.%s.name" % id)
	_kind.text = tr("ui.placement.link")
	var texts := PackedStringArray([tr("ui.placement.link_shield") % roundi(effect["shield"] * 100.0)])
	if effect["type"] != "":
		texts.append(tr("ui.placement.duo_%s" % effect["type"]))
	_set_lines(texts)
	show()


func show_hint(first: String, second: String) -> void:
	_title.text = tr("ui.placement.hint_title")
	_kind.text = ""
	_set_lines(PackedStringArray([tr("ui.placement.hint") % [first, second]]))
	show()


func get_title_text() -> String:
	return _title.text if visible else ""


func get_line_texts() -> PackedStringArray:
	return PackedStringArray(_lines.get_children().map(
			func(line: Label) -> String: return line.text))


func _set_lines(texts: PackedStringArray) -> void:
	for line in _lines.get_children():
		_lines.remove_child(line)
		line.queue_free()
	for text in texts:
		var line := Label.new()
		line.theme_type_variation = &"SmallLabel"
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.text = text
		_lines.add_child(line)
