class_name MistView
extends Control
## A region still in the Mist (#807): the fog, what lifts it, how far the player is, and the way
## back. The picture of the region is never loaded here. Display only.

signal back_requested

var _text := Label.new()
var _bar := ProgressBar.new()
var _level := Label.new()
var _back := Button.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	var fog := FogLayers.new()
	fog.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fog)
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.set_anchors_preset(PRESET_HCENTER_WIDE)
	card.offset_left = 24
	card.offset_right = -24
	card.grow_vertical = GROW_DIRECTION_BOTH
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	card.add_child(column)
	var title := Label.new()
	title.name = "Title"
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override(&"font_size", 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(title)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.theme_type_variation = &"SmallLabel"
	column.add_child(_text)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	column.add_child(line)
	_bar.show_percentage = false
	_bar.theme_type_variation = &"EnergyBar"
	_bar.custom_minimum_size.y = 8
	_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	_bar.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(_bar)
	_level.theme_type_variation = &"SmallLabel"
	line.add_child(_level)
	_back.theme_type_variation = &"PrimaryButton"
	_back.custom_minimum_size.y = 56
	_back.set_anchors_preset(PRESET_BOTTOM_WIDE)
	_back.offset_left = 24
	_back.offset_right = -24
	_back.offset_top = -72
	_back.offset_bottom = -16
	_back.pressed.connect(func() -> void: back_requested.emit())
	add_child(_back)


## `how` says what lifts the Mist; the player stands at level `number` of `total`, in the region
## the button `back` returns to.
func show_mist(how: String, number: int, total: int, back: String) -> void:
	(find_child("Title", true, false) as Label).text = tr("ui.region.fog_title")
	_text.text = how
	_bar.max_value = total
	_bar.value = number - 1
	_level.text = tr("ui.region.level_of") % [number, total]
	_back.text = back
	show()


func get_text() -> String:
	return _text.text


func get_level_text() -> String:
	return _level.text


func get_back_button() -> Button:
	return _back
