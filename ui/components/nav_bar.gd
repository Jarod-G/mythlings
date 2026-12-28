class_name NavBar
extends Control
## Bottom navigation bar (E7-2, E10-8, E11-9, #931): five entries without a frame, icon and name,
## the adventure one (home) wider in the middle, the current one on a framed plate with its name lit;
## a small red dot marks something waiting.
## Every tab is always open: locked content says so inside it. Display only.

signal tab_selected(tab: String)

const TABS: Array[String] = ["storyteller", "grimoire", "home", "events", "shop"]
## The 24 px icons, drawn at twice their size (#938).
const ICON := "res://assets/sprites/ui/icons/nav_%s_24.png"
const ICONS := {"storyteller": "storyteller", "grimoire": "grimoire", "home": "adventure",
		"events": "events", "shop": "shop"}
const ICON_SIZE := Vector2(48, 48)
## From the top of an icon to its name: the doubled art ends about 6 px above it.
const ICON_FEET := 52.0
const CENTRE := "home"
## The buttons hold the names too.
const TAB_SIZE := Vector2(48, 72)
const CENTRE_SIZE := Vector2(56, 80)
## The current entry stands this much higher.
const RAISE := 8.0
const SPACING := 2
const CAPTION_HEIGHT := 16.0
## The names stand this much above the bottom, inside the plate.
const CAPTION_LIFT := 6.0
const BADGE_SIZE := 12.0
const CAPTION_FONT_SIZE := 13
const NOTICE_SECONDS := 2.5

var _buttons := {}  # tab -> Button
var _badges := {}  # tab -> Badge
var _icons := {}  # tab -> TextureRect
var _current := ""
var _row := HBoxContainer.new()
var _captions := {}  # tab -> Label
var _notice := PanelContainer.new()
var _notice_label := Label.new()
var _notice_timer := Timer.new()


func _init() -> void:
	custom_minimum_size.y = CENTRE_SIZE.y
	_row.add_theme_constant_override("separation", SPACING)
	_row.set_anchors_preset(PRESET_FULL_RECT)
	_row.sort_children.connect(_place_captions, CONNECT_DEFERRED)
	add_child(_row)
	for tab in TABS:
		_add_tab(tab)
	for tab in TABS:
		_add_caption(tab)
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


func set_badge(tab: String, shown: bool) -> void:
	_badges[tab].visible = shown


func has_badge(tab: String) -> bool:
	return _badges[tab].visible


## Marks `tab` as the current one, without emitting `tab_selected`.
func set_current(tab: String) -> void:
	_current = tab
	_press_current()
	_notice.hide()
	_place_captions()


func get_current() -> String:
	return _current


func get_caption() -> String:
	return _captions[_current].text if _captions.has(_current) else ""


## The name shown under `tab`.
func get_tab_caption(tab: String) -> String:
	return _captions[tab].text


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
	button.pressed.connect(_on_pressed.bind(tab))
	_row.add_child(button)
	_buttons[tab] = button
	var badge := Badge.new()
	badge.show_dot()
	badge.hide()
	badge.size = Vector2(BADGE_SIZE, BADGE_SIZE)
	button.add_child(badge)
	_badges[tab] = badge
	var icon := TextureRect.new()
	icon.texture = load(ICON % ICONS[tab])
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.size = ICON_SIZE
	button.add_child(icon)
	# The badge over the icon: by tree order, never z_index, which would win over popups (#962).
	button.move_child(badge, -1)
	_icons[tab] = icon


## The picture of `tab`, drawn over its button.
func get_tab_icon(tab: String) -> TextureRect:
	return _icons[tab]


## The owner decides the current tab: a tap alone changes nothing.
func _on_pressed(tab: String) -> void:
	_press_current()
	tab_selected.emit(tab)


func _press_current() -> void:
	for tab in TABS:
		_buttons[tab].set_pressed_no_signal(tab == _current)
		var size_of_tab := CENTRE_SIZE if tab == CENTRE else TAB_SIZE
		if tab == _current and tab != CENTRE:
			size_of_tab.y += RAISE
		_buttons[tab].custom_minimum_size = size_of_tab
		if _captions.has(tab):
			_captions[tab].add_theme_color_override("font_color",
					UiThemeBuilder.SELECTED_TEXT if tab == _current else UiPalette.TEXT)


func _add_caption(tab: String) -> void:
	var label := Label.new()
	label.text = tr("ui.nav.%s" % tab)
	label.theme_type_variation = &"SmallLabel"
	label.add_theme_font_size_override("font_size", CAPTION_FONT_SIZE)
	# Full contrast on the background (4.5:1 at least), not the dimmed small text.
	label.add_theme_color_override("font_color", UiPalette.TEXT)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(label)
	_captions[tab] = label


## Centres each name under its button, kept inside the bar, with the icon just over it (it may stand
## a few pixels above the bar) and the badge on the icon's corner.
func _place_captions() -> void:
	for tab in TABS:
		var button: Button = _buttons[tab]
		var label: Label = _captions[tab]
		label.reset_size()
		var x := button.position.x + (button.size.x - label.size.x) / 2.0
		label.position = Vector2(clampf(x, 0.0, maxf(size.x - label.size.x, 0.0)),
				size.y - CAPTION_HEIGHT - CAPTION_LIFT)
		var icon: TextureRect = _icons[tab]
		icon.position = Vector2((button.size.x - ICON_SIZE.x) / 2.0,
				label.position.y - ICON_FEET - button.position.y).round()
		_badges[tab].position = icon.position + Vector2(ICON_SIZE.x - BADGE_SIZE, 0.0)


func _place_notice() -> void:
	_notice.position = Vector2((size.x - _notice.size.x) / 2.0, -_notice.size.y - 8.0)
