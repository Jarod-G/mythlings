class_name SummaryPanel
extends Control
## The "Bilan" of a fight (#746) over the result screen: one row per monster of the team, three
## tabs, sorted, the best one marked with a crown. Display only: the figures are `FightSummary`'s.

signal closed

const TABS: Array[String] = ["damage", "healing", "taken"]

var _summary := {}
var _share := false
var _tab := "damage"
var _tabs := {}  # tab -> Button
var _rows := VBoxContainer.new()
var _close := Button.new()
var _elements := {}


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	hide()
	var shade := ColorRect.new()
	shade.color = UiPalette.BACKGROUND
	shade.set_anchors_preset(PRESET_FULL_RECT)
	add_child(shade)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 16)
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	var title := Label.new()
	title.text = "ui.summary.title"
	title.theme_type_variation = &"TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var bar := HBoxContainer.new()
	box.add_child(bar)
	var group := ButtonGroup.new()
	for tab in TABS:
		var button := Button.new()
		button.text = "ui.summary.%s" % tab
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(0, 48)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", UiThemeBuilder.FONT_SIZE_SMALL)
		button.pressed.connect(select.bind(tab))
		bar.add_child(button)
		_tabs[tab] = button
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(scroll)
	_rows.size_flags_horizontal = SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", 8)
	scroll.add_child(_rows)
	_close.text = "ui.summary.close"
	_close.custom_minimum_size = Vector2(0, 56)
	_close.theme_type_variation = &"PrimaryButton"
	_close.pressed.connect(close)
	box.add_child(_close)


## `summary` is a `FightSummary`; `share` also shows each part of the total damage (Titan, Echo).
## `elements` is monster_id -> element id.
func open(summary: Dictionary, share: bool, elements: Dictionary = {}) -> void:
	_elements = elements
	_summary = summary
	_share = share
	select(TABS[0])
	show()


func close() -> void:
	if visible:
		hide()
		closed.emit()


func select(tab: String) -> void:
	_tab = tab
	# Without a signal the button group does not release the others: each tab is set.
	for id: String in _tabs:
		_tabs[id].set_pressed_no_signal(id == tab)
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var entries: Array = _summary["units"].duplicate()
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["uid"] < b["uid"] if _value(a) == _value(b) else _value(a) > _value(b))
	var other: int = _summary["other"] if tab == "damage" else 0
	var total := other
	var top := other
	for entry: Dictionary in entries:
		total += _value(entry)
		top = maxi(top, _value(entry))
	var best: int = _value(entries[0]) if not entries.is_empty() else 0
	for entry: Dictionary in entries:
		var name_text := tr("monster.%s.name" % entry["monster_id"])
		_rows.add_child(_row(entry["monster_id"], name_text, _value(entry), top, total,
				best > 0 and _value(entry) == best))
	if other > 0:
		_rows.add_child(_row("", tr("ui.summary.other"), other, top, total, false))


func get_rows() -> Array:
	return _rows.get_children()


func get_tab_button(tab: String) -> Button:
	return _tabs[tab]


func get_close_button() -> Button:
	return _close


func _value(entry: Dictionary) -> int:
	return entry["healing"] + entry["shielding"] if _tab == "healing" else entry[_tab]


func _row(monster_id: String, name_text: String, value: int, top: int, total: int,
		best: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.set_meta(&"monster_id", monster_id)
	row.set_meta(&"value", value)
	row.set_meta(&"best", best)
	var picture := Control.new()
	picture.custom_minimum_size = Vector2(48, 48)
	if monster_id != "":
		var portrait := MonsterPortrait.new()
		picture.add_child(portrait)
		portrait.show_monster(monster_id, _elements.get(monster_id, ""), true)
	row.add_child(picture)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(column)
	var line := HBoxContainer.new()
	column.add_child(line)
	var label := Label.new()
	label.text = name_text
	label.theme_type_variation = &"SmallLabel"
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.clip_text = true
	line.add_child(label)
	if best:
		line.add_child(_crown())
	var number := Label.new()
	number.theme_type_variation = &"SmallLabel"
	number.text = NumberFormat.compact(value)
	if _share and _tab == "damage" and total > 0:
		number.text += " · %d %%" % roundi(100.0 * value / total)
	if best:
		number.add_theme_color_override("font_color", UiPalette.GOLD)
	line.add_child(number)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.max_value = maxi(top, 1)
	bar.value = value
	column.add_child(bar)
	return row


## A small gold crown, the second sign of the best one.
func _crown() -> Control:
	var crown := Control.new()
	crown.custom_minimum_size = Vector2(16, 16)
	crown.size_flags_vertical = SIZE_SHRINK_CENTER
	crown.draw.connect(func() -> void:
		crown.draw_colored_polygon(PackedVector2Array([Vector2(1, 4), Vector2(5, 8), Vector2(8, 2),
				Vector2(11, 8), Vector2(15, 4), Vector2(13, 13), Vector2(3, 13)]), UiPalette.GOLD))
	return crown
