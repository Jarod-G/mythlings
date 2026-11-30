class_name NavBar
extends Control
## Bottom navigation bar (E7-2, E10-8): six square icon buttons, the adventure one (home) raised,
## the middle, the current one pressed in with its name under it. A locked tab shows a padlock and
## tells its condition on a tap; a red "!" marks something waiting. Display only.

signal tab_selected(tab: String)

const TABS: Array[String] = ["team", "grimoire", "home", "well", "echo", "titan"]
const ICONS := {"team": "nav_team", "grimoire": "nav_grimoire", "home": "nav_adventure", "well": "mode_well", "echo": "mode_echo", "titan": "mode_titan"}
const CENTRE := "home"
const TAB_SIZE := Vector2(48, 56)
const CENTRE_SIZE := Vector2(56, 64)
const CENTRE_ICON_WIDTH := 48
const SPACING := 2
const CAPTION_HEIGHT := 16.0
const BADGE_SIZE := 24.0
const LOCKED_ICON_ALPHA := 0.7
const NOTICE_SECONDS := 2.5

var _buttons := {}  # tab -> Button
var _badges := {}  # tab -> Badge
var _conditions := {}  # locked tab -> condition
var _current := ""
var _row := HBoxContainer.new()
var _caption := Label.new()
var _notice := PanelContainer.new()
var _notice_label := Label.new()
var _notice_timer := Timer.new()


func _init() -> void:
	custom_minimum_size.y = CENTRE_SIZE.y + CAPTION_HEIGHT
	_row.add_theme_constant_override("separation", SPACING)
	_row.set_anchors_preset(PRESET_FULL_RECT)
	_row.offset_bottom = -CAPTION_HEIGHT
	_row.sort_children.connect(_place_caption, CONNECT_DEFERRED)
	add_child(_row)
	for tab in TABS:
		_add_tab(tab)
	_caption.theme_type_variation = &"SmallLabel"
	# Full contrast on the background (4.5:1 at least), not the dimmed small text.
	_caption.add_theme_color_override("font_color", UiPalette.TEXT)
	add_child(_caption)
	_notice.theme_type_variation = &"Card"
	_notice.mouse_filter = MOUSE_FILTER_IGNORE
	_notice.add_child(_notice_label)
	_notice.resized.connect(_place_notice)
	_notice.hide()
	add_child(_notice)
	_notice_timer.one_shot = true
	_notice_timer.wait_time = NOTICE_SECONDS
	_notice_timer.timeout.connect(_notice.hide)
	add_child(_notice_timer)
	resized.connect(_place_notice)


## `condition` is the text told on a tap on a locked tab; empty to unlock it.
func set_lock(tab: String, condition: String) -> void:
	var button: Button = _buttons[tab]
	if condition.is_empty():
		_conditions.erase(tab)
	else:
		_conditions[tab] = condition
		_badges[tab].hide()
	button.icon = UiIcons.texture("lock" if is_locked(tab) else ICONS[tab], 24)
	button.self_modulate.a = LOCKED_ICON_ALPHA if is_locked(tab) else 1.0


func is_locked(tab: String) -> bool:
	return _conditions.has(tab)


func get_condition(tab: String) -> String:
	return _conditions.get(tab, "")


## A locked tab never has a badge.
func set_badge(tab: String, shown: bool) -> void:
	_badges[tab].visible = shown and not is_locked(tab)


func has_badge(tab: String) -> bool:
	return _badges[tab].visible


## Marks `tab` as the current one, without emitting `tab_selected`.
func set_current(tab: String) -> void:
	_current = tab
	_press_current()
	_caption.text = tr("ui.nav.%s" % tab) if _buttons.has(tab) else ""
	_notice.hide()
	_place_caption()


func get_current() -> String:
	return _current


func get_caption() -> String:
	return _caption.text


## A short message above the bar, gone after a moment.
func show_notice(text: String) -> void:
	_notice_label.text = text
	_notice.show()
	_notice.reset_size()
	_place_notice()
	if is_inside_tree():
		_notice_timer.start()


## The message shown, "" when none is.
func get_notice_text() -> String:
	return _notice_label.text if _notice.visible else ""


func get_tab_button(tab: String) -> Button:
	return _buttons.get(tab)


func _add_tab(tab: String) -> void:
	var button := Button.new()
	button.theme_type_variation = &"NavButton"
	button.custom_minimum_size = CENTRE_SIZE if tab == CENTRE else TAB_SIZE
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.size_flags_vertical = SIZE_SHRINK_END
	button.toggle_mode = true
	button.icon = UiIcons.texture(ICONS[tab], 24)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if tab == CENTRE:
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", CENTRE_ICON_WIDTH)
	button.pressed.connect(_on_pressed.bind(tab))
	_row.add_child(button)
	_buttons[tab] = button
	var badge := Badge.new()
	badge.show_alert()
	badge.hide()
	badge.set_anchors_preset(PRESET_TOP_RIGHT)
	badge.offset_left = -BADGE_SIZE
	badge.offset_top = -4.0
	button.add_child(badge)
	_badges[tab] = badge


## The owner decides the current tab: a tap alone changes nothing.
func _on_pressed(tab: String) -> void:
	_press_current()
	if is_locked(tab):
		show_notice(_conditions[tab])
	else:
		tab_selected.emit(tab)


func _press_current() -> void:
	for tab in TABS:
		_buttons[tab].set_pressed_no_signal(tab == _current)


## Centres the name under the current button, kept inside the bar.
func _place_caption() -> void:
	if not _buttons.has(_current):
		return
	var button: Button = _buttons[_current]
	_caption.reset_size()
	var x := button.position.x + (button.size.x - _caption.size.x) / 2.0
	_caption.position = Vector2(clampf(x, 0.0, maxf(size.x - _caption.size.x, 0.0)),
			size.y - CAPTION_HEIGHT)


func _place_notice() -> void:
	_notice.position = Vector2((size.x - _notice.size.x) / 2.0, -_notice.size.y - 8.0)
