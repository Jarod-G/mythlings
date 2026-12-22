class_name FightSpeedRow
extends HBoxContainer
## Réglages > Affichage (E10-65): the speed fights start at, one button per replay speed. Shares
## `settings.cfg` with the fight's own speed button, so both always agree.

var store := FightSpeed.new()
var _buttons := {}
var _group := ButtonGroup.new()


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = tr("ui.settings.fight_speed")
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	# The three speeds sit in one dark pill.
	var pill := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.OUTLINE
	box.set_corner_radius_all(10)
	box.set_content_margin_all(2)
	pill.add_theme_stylebox_override("panel", box)
	pill.size_flags_vertical = SIZE_SHRINK_CENTER
	add_child(pill)
	pill.add_child(row)
	for speed in CombatReplay.SPEEDS:
		var button := Button.new()
		button.text = "x%d" % speed
		button.toggle_mode = true
		button.theme_type_variation = &"NavButton"
		button.button_group = _group
		button.custom_minimum_size = Vector2(48, 48)
		button.pressed.connect(func() -> void: store.save_speed(speed))
		row.add_child(button)
		_buttons[speed] = button
	refresh()


## Shows the saved speed again (the fight may have changed it).
func refresh() -> void:
	var speed := store.load_speed(CombatReplay.SPEEDS)
	for each: int in _buttons:
		_buttons[each].set_pressed_no_signal(each == speed)


func get_button(speed: int) -> Button:
	return _buttons[speed]


func get_speed() -> int:
	for each: int in _buttons:
		if _buttons[each].button_pressed:
			return each
	return 0
