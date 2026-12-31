class_name SettingsCard
extends PanelContainer
## A card of the settings (#775): rows one under another with a thin line between those shown, the
## gold title of a group, and the round switches: a flame on green for on, a moon on dark for off. Display only.

const ROW_HEIGHT := 48.0
const GAP := 9
const TITLE_SIZE := 22
const TITLE_GROUP := &"settings_titles"
var _rows := VBoxContainer.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	theme_type_variation = &"Card"
	_rows.add_theme_constant_override(&"separation", GAP)
	_rows.mouse_filter = MOUSE_FILTER_PASS
	add_child(_rows)
	_rows.sort_children.connect(queue_redraw)


func add_row(row: Control) -> void:
	_rows.add_child(row)


## The lines between the rows shown.
func _draw() -> void:
	var first := true
	for row: Control in _rows.get_children():
		if not row.visible:
			continue
		if not first:
			var y := _rows.position.y + row.position.y - ceilf(GAP / 2.0)
			draw_rect(Rect2(_rows.position.x, y, _rows.size.x, 1.0), UiPalette.PANEL_LIGHT)
		first = false


## The gold name of a group of cards.
static func title(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"TitleLabel"
	label.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	label.text = text
	label.add_to_group(TITLE_GROUP)
	return label


## A switch as a row of a card: no frame, the wood switch of the theme.
static func dress_switch(button: CheckButton) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus",
			&"disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.custom_minimum_size.y = ROW_HEIGHT
	button.mouse_filter = MOUSE_FILTER_PASS
