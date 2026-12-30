class_name AtelierParchment
extends PanelContainer
## The parchment of the Atelier (#1000): what the picked item does and "Porté" beside "Nouveau",
## losses red with a down arrow, gains green with an up arrow. On a short screen the name and the
## second line go. Display only: the values come from StorytellerGear.

const INK := UiThemeBuilder.INK
const AMBER := Color("8a4f0a")
const GAIN := Color("2f5d2a")
const LOSS := Color("8c1f35")
const BOX := Color("c8a96f")
const ARROW := Vector2(9, 8)
## Least widths of the wrapped lines: at width 0, before the layout, they would be very tall and
## the column would keep that height.
const LINE_WIDTH := 300.0
const STAT_WIDTH := 80.0

var _rules: StorytellerGear
var _column := VBoxContainer.new()
var _worn := {}


func _init(rules: StorytellerGear) -> void:
	_rules = rules
	name = "Parchment"
	theme_type_variation = &"ParchmentCard"
	mouse_filter = MOUSE_FILTER_IGNORE
	_column.add_theme_constant_override(&"separation", 2)
	_column.mouse_filter = MOUSE_FILTER_IGNORE
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_column)


## `data`: {key, title, note, compare (bool), gives ({token} text), reason}. `short` drops the name
## and the note, unless `data` says to keep them (`keep`: both, `keep_note`).
func show_data(data: Dictionary, short: bool) -> void:
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	# Out of sight with nothing to say, its room kept.
	modulate.a = 0.0 if data.is_empty() else 1.0
	if data.is_empty():
		return
	var key: String = data["key"]
	var model := key.get_slice(":", 0)
	if not short or data.get("keep", false):
		var title := _label(data["title"], 16)
		title.name = "Title"
		title.theme_type_variation = &"TitleLabel"
		title.add_theme_color_override(&"font_color", INK)
		title.add_theme_constant_override(&"outline_size", 0)
		title.custom_minimum_size.x = LINE_WIDTH
		_column.add_child(title)
	var parts := _rules.item_parts(key)
	var sentence := _rich("[center]%s [color=#%s]%s[/color][/center]" % [
			tr("gear.%s.sentence" % model), AMBER.to_html(false),
			_unbroken(GearLines.value_text(parts["effect"], parts["value"]))])
	sentence.name = "Sentence"
	_column.add_child(sentence)
	var note: String = data.get("note", "")
	if note != "" and (not short or data.get("keep", false) or data.get("keep_note", false)):
		var line := _label(note, 11)
		line.name = "Note"
		line.custom_minimum_size.x = LINE_WIDTH
		_column.add_child(line)
	if data.get("compare", false):
		_column.add_child(_compare(key))
	if data.get("gives", "") != "":
		var gives := CostLabel.new()
		gives.name = "Gives"
		gives.custom_minimum_size.x = LINE_WIDTH
		gives.add_theme_color_override(&"default_color", INK)
		gives.add_theme_constant_override(&"outline_size", 0)
		gives.add_theme_font_size_override(&"normal_font_size", 13)
		gives.show_cost(data["gives"])
		_column.add_child(gives)
	var reason: String = data.get("reason", "")
	if reason != "":
		var line := _label(reason, 12)
		line.name = "Reason"
		line.custom_minimum_size.x = LINE_WIDTH
		line.add_theme_color_override(&"font_color", LOSS)
		_column.add_child(line)


## The worn item of the slot of `key` beside it. The player's worn key is given by `set_worn`.
func _compare(key: String) -> HBoxContainer:
	var slot := _rules.slot_of(key.get_slice(":", 0))
	var worn_key: String = _worn.get(slot, "") if _worn.get(slot) != null else ""
	var worn: Dictionary = {} if worn_key == "" else _rules.item_stats(worn_key)
	var new := _rules.item_stats(key)
	var row := HBoxContainer.new()
	row.name = "Compare"
	row.add_theme_constant_override(&"separation", 4)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	var lost := worn.keys().filter(
			func(stat: String) -> bool: return worn[stat] > new.get(stat, 0))
	var won := new.keys().filter(func(stat: String) -> bool: return new[stat] > worn.get(stat, 0))
	# Nothing lost: the worn values the new item raises, in plain ink.
	var shown := lost if not lost.is_empty() else won.filter(
			func(stat: String) -> bool: return worn.has(stat))
	row.add_child(_side("Worn", "ui.atelier.worn_tag", slot, worn_key, worn, shown,
			-1 if not lost.is_empty() else 0))
	var arrow := _label("›", 18)
	arrow.custom_minimum_size.x = 0.0
	arrow.size_flags_horizontal = SIZE_SHRINK_CENTER
	arrow.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(arrow)
	row.add_child(_side("New", "ui.atelier.new_tag", slot, key, new, won, 1))
	return row



## slot -> worn item key or null.
func set_worn(equipped: Dictionary) -> void:
	_worn = equipped


## One box: the picture and one line per stat of `stats`; `way` 1 is a gain, -1 a loss, 0 neither.
func _side(id: String, caption: String, slot: String, key: String, values: Dictionary,
		stats: Array, way: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = id
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = BOX
	box.border_color = UiPalette.EDGE
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(3)
	panel.add_theme_stylebox_override(&"panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var picture := PixelArt.new(1.0, 28.0)
	picture.visible = key != ""
	picture.show_item(slot, key)
	picture.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(picture)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 0)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(column)
	var head := _label(tr(caption), 11)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	column.add_child(head)
	if key == "":
		var nothing := _label(tr("ui.gear.nothing"), 12)
		nothing.name = "Stat"
		nothing.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(nothing)
	for stat: String in stats:
		column.add_child(_stat_line(stat, values[stat], way))
	return panel


func _stat_line(stat: String, value: int, way: int) -> HBoxContainer:
	var color: Color = INK if way == 0 else (GAIN if way > 0 else LOSS)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 3)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	if way != 0:
		var arrow := Control.new()
		arrow.name = "Up" if way > 0 else "Down"
		arrow.custom_minimum_size = ARROW
		arrow.size_flags_vertical = SIZE_SHRINK_CENTER
		arrow.mouse_filter = MOUSE_FILTER_IGNORE
		var tip := 0.0 if way > 0 else ARROW.y
		arrow.draw.connect(func() -> void:
			arrow.draw_colored_polygon(PackedVector2Array([Vector2(ARROW.x / 2.0, tip),
					Vector2(ARROW.x, ARROW.y - tip), Vector2(0, ARROW.y - tip)]), color))
		line.add_child(arrow)
	var text := _label("%s %s" % [tr("gear.stat_short.%s" % stat),
			_unbroken(GearLines.value_text(stat, value).trim_prefix("+"))], 11)
	text.name = "Stat"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.add_theme_color_override(&"font_color", color)
	line.add_child(text)
	return line


## A number never leaves its "%" on the next line.
static func _unbroken(value: String) -> String:
	return value.replace(" %", "\u00a0%")


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"ParchmentLabel"
	label.add_theme_font_size_override(&"font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.custom_minimum_size.x = STAT_WIDTH
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label


func _rich(text: String) -> RichTextLabel:
	var line := RichTextLabel.new()
	line.bbcode_enabled = true
	line.fit_content = true
	line.scroll_active = false
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.custom_minimum_size.x = LINE_WIDTH
	line.add_theme_font_size_override(&"normal_font_size", 13)
	line.add_theme_color_override(&"default_color", INK)
	line.add_theme_constant_override(&"outline_size", 0)
	line.text = text
	return line
