class_name SettingsCard
extends PanelContainer
## A card of the settings (#775): rows one under another with a thin line between those shown, the
## gold title of a group, and the amber pill switches. Display only.

const ROW_HEIGHT := 48.0
const GAP := 9
const TITLE_SIZE := 22
const TITLE_GROUP := &"settings_titles"
const PILL := Vector2i(44, 26)
const KNOB := 10.0

static var _pills := {}  # on -> ImageTexture

var _rows := VBoxContainer.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.PANEL
	box.border_color = UiPalette.PANEL_LIGHT
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	box.set_content_margin_all(4)
	box.content_margin_left = 12
	box.content_margin_right = 12
	add_theme_stylebox_override(&"panel", box)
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


## A switch as a row of a card: no frame, an amber pill when on.
static func dress_switch(button: CheckButton) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus",
			&"disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for icon: Array in [[&"checked", true], [&"unchecked", false]]:
		button.add_theme_icon_override(icon[0], _pill(icon[1]))
	button.custom_minimum_size.y = ROW_HEIGHT
	button.mouse_filter = MOUSE_FILTER_PASS


## An amber volume bar on a dark track.
static func dress_slider(slider: HSlider) -> void:
	for part: Array in [[&"slider", UiPalette.OUTLINE], [&"grabber_area", UiPalette.PRIMARY],
			[&"grabber_area_highlight", UiPalette.PRIMARY]]:
		var box := StyleBoxFlat.new()
		box.bg_color = part[1]
		box.set_corner_radius_all(4)
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		slider.add_theme_stylebox_override(part[0], box)


static func _pill(on: bool) -> Texture2D:
	if _pills.has(on):
		return _pills[on]
	var image := Image.create_empty(PILL.x, PILL.y, false, Image.FORMAT_RGBA8)
	var radius := PILL.y / 2.0
	var knob := Vector2(PILL.x - radius if on else radius, radius)
	var track := UiPalette.PRIMARY if on else UiPalette.MUTED
	for x in PILL.x:
		for y in PILL.y:
			var at := Vector2(x + 0.5, y + 0.5)
			var near := Vector2(clampf(at.x, radius, PILL.x - radius), radius)
			var color := Color(track, clampf(radius - at.distance_to(near) + 0.5, 0.0, 1.0))
			var dot := clampf(KNOB - at.distance_to(knob) + 0.5, 0.0, 1.0)
			image.set_pixel(x, y, color.blend(Color(UiPalette.TEXT, dot)))
	_pills[on] = ImageTexture.create_from_image(image)
	return _pills[on]
