class_name NavBar
extends HBoxContainer
## Bottom navigation bar (E7-2): five tabs, the current one pressed in. A locked tab cannot be
## pressed and shows its condition under its name. Display only.

signal tab_selected(tab: String)

const TABS: Array[String] = ["home", "team", "grimoire", "well", "boss"]
const TAB_SIZE := Vector2(56, 56)
const SPACING := 8

var _buttons := {}  # tab -> Button
var _group := ButtonGroup.new()


func _init() -> void:
	add_theme_constant_override("separation", SPACING)
	for tab in TABS:
		var button := Button.new()
		button.theme_type_variation = &"NavButton"
		button.custom_minimum_size = TAB_SIZE
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_group = _group
		button.pressed.connect(func() -> void: tab_selected.emit(tab))
		add_child(button)
		_buttons[tab] = button


func _ready() -> void:
	for tab in TABS:
		if not _buttons[tab].disabled:
			_buttons[tab].text = tr("ui.nav.%s" % tab)


## `condition` is the text shown on a locked tab; empty to unlock it.
func set_lock(tab: String, condition: String) -> void:
	var button: Button = _buttons[tab]
	button.disabled = not condition.is_empty()
	button.text = tr("ui.nav.%s" % tab) + ("" if condition.is_empty() else "\n" + condition)


## Marks `tab` as the current one, without emitting `tab_selected`.
func set_current(tab: String) -> void:
	_buttons[tab].set_pressed_no_signal(true)
	for other in TABS:
		if other != tab:
			_buttons[other].set_pressed_no_signal(false)


func get_current() -> String:
	for tab in TABS:
		if _buttons[tab].button_pressed:
			return tab
	return ""


func get_tab_button(tab: String) -> Button:
	return _buttons.get(tab)
