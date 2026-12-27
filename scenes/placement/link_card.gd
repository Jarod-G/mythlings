class_name LinkCard
extends PanelContainer
## The card under the placement grid (#874): an active hidden link with what it gives, or, for two
## linked monsters apart, a hint that names neither the link nor its effect. Display only.

const SUPPORT_ICON := preload("res://assets/sprites/icon_order_support.png")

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
	_title.theme_type_variation = &"TitleLabel"
	_title.add_theme_font_size_override(&"font_size", PlacementScreen.TITLE_SIZE)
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
	var icons: Array[Texture2D] = [UiIcons.texture("stat_def")]
	if effect["type"] != "":
		var duo := tr("link.%s.duo" % id)
		texts.append(tr("ui.placement.duo") % (duo.left(1).to_lower() + duo.substr(1)))
		icons.append(SUPPORT_ICON if effect["type"] == "heal" else UiIcons.texture("stat_atk"))
	_set_lines(texts, icons)
	show()


func show_hint(first: String, second: String) -> void:
	_title.text = tr("ui.placement.hint_title")
	_kind.text = ""
	_set_lines(PackedStringArray([tr("ui.placement.hint") % [first, second]]), [])
	show()


func get_title_text() -> String:
	return _title.text if visible else ""


func get_line_texts() -> PackedStringArray:
	return PackedStringArray(_lines.get_children().map(
			func(row: Node) -> String: return (row.get_child(-1) as Label).text))


func _set_lines(texts: PackedStringArray, icons: Array[Texture2D]) -> void:
	for row in _lines.get_children():
		_lines.remove_child(row)
		row.queue_free()
	for i in texts.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 6)
		_lines.add_child(row)
		if i < icons.size():
			var icon := TextureRect.new()
			icon.texture = icons[i]
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.custom_minimum_size = Vector2(16, 16)
			icon.size_flags_vertical = SIZE_SHRINK_CENTER
			row.add_child(icon)
		var line := Label.new()
		line.theme_type_variation = &"SmallLabel"
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.size_flags_horizontal = SIZE_EXPAND_FILL
		line.text = texts[i]
		row.add_child(line)
