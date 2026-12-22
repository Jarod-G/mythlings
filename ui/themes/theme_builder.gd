class_name UiThemeBuilder
extends RefCounted
## Builds the game's Godot theme (dark fantasy kawaii, docs/UI.md) from UiPalette and the two
## fonts: rounded flat boxes. `ui/themes/main_theme.tres` is generated from it by
## `ui/themes/build_theme.gd` (see ui/themes/README.md): edit this file, not the .tres.

## Body, buttons and numbers: a rounded vector font (OFL), with tabular digits (#214).
const FONT_PATH := "res://assets/fonts/Nunito.ttf"
const FONT_WEIGHT := 700
const TITLE_FONT_PATH := "res://assets/fonts/AlagardFR.ttf"

## Font sizes, in virtual pixels (360×640 viewport ≈ dp on a phone). Never below 12.
const FONT_SIZE_SMALL := 13
const FONT_SIZE_DEFAULT := 16
## Alagard is crisp at multiples of its grid only.
const TITLE_FONT_GRID := 16
const FONT_SIZE_TITLE := 32

## Corner radius and borders, in virtual pixels; spacing follows an 8 px grid.
const RADIUS := 8
## Half of a 56 px round button.
const ROUND_RADIUS := 28
const CHIP_RADIUS := 12
const BORDER := 2
## Depth of a button: its dark lower edge, which a press takes away.
const PRESS_OFFSET := 3
const GLOW_SIZE := 4
## Dark strokes: around a button, and around text so that it reads on any background.
const BUTTON_OUTLINE := 2
const EDGE_SIZE := 5
const TEXT_OUTLINE := 4
const SMALL_TEXT_OUTLINE := 2

const CONTENT_MARGIN_H := 12
const CONTENT_MARGIN_V := 8
const NAV_MARGIN_H := 2
## Scrollbars: a thin grabber, no track.
const SCROLL_WIDTH := 4
## Dropdown rows are this tall at least (GDD §8: touch targets).
const MENU_ROW := 48
## What the body font takes of a row.
const MENU_LINE := 20
const MENU_MARK := "res://assets/sprites/ui/icons/menu_mark_%s_16.png"


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = _body_font()
	theme.default_font_size = FONT_SIZE_DEFAULT

	_add_labels(theme)
	_add_buttons(theme)
	_add_panels(theme)
	_add_bars(theme)
	_add_kit(theme)
	_add_scrollbars(theme)
	_add_dropdowns(theme)
	return theme


static func _add_labels(theme: Theme) -> void:
	theme.set_color("font_color", "Label", UiPalette.TEXT)
	_outline(theme, "Label", SMALL_TEXT_OUTLINE + 1)
	theme.set_type_variation("SmallLabel", "Label")
	theme.set_font_size("font_size", "SmallLabel", FONT_SIZE_SMALL)
	theme.set_color("font_color", "SmallLabel", UiPalette.TEXT_DIM)
	_outline(theme, "SmallLabel", SMALL_TEXT_OUTLINE)
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_font_size("font_size", "TitleLabel", FONT_SIZE_TITLE)
	theme.set_font("font", "TitleLabel", _title_font())
	theme.set_color("font_color", "TitleLabel", UiPalette.GOLD)
	_outline(theme, "TitleLabel", TEXT_OUTLINE)


## The body font in bold, every digit the same width so that counters and stats do not move.
static func _body_font() -> FontVariation:
	var server := TextServerManager.get_primary_interface()
	var font := FontVariation.new()
	font.base_font = load(FONT_PATH)
	font.variation_opentype = {server.name_to_tag("wght"): FONT_WEIGHT}
	font.opentype_features = {server.name_to_tag("tnum"): 1, server.name_to_tag("liga"): 0}
	return font


static func _title_font() -> FontVariation:
	var font := FontVariation.new()
	font.base_font = load(TITLE_FONT_PATH)
	font.fallbacks = [_body_font()]
	return font


static func _add_buttons(theme: Theme) -> void:
	# A brown inset; green is kept for confirming and for toggles that are on.
	_style_button(theme, "Button", UiPalette.PANEL_LIGHT, UiPalette.TEXT)
	_add_gold_trim(theme, "Button")
	_add_toggle(theme)
	for kind: Array in [["ConfirmButton", UiPalette.CONFIRM, UiPalette.DEEP],
			["DangerButton", UiPalette.DANGER, UiPalette.DANGER_EDGE]]:
		theme.set_type_variation(kind[0], "Button")
		_style_button(theme, kind[0], kind[1], UiPalette.TEXT, kind[2], kind[2])
	# One main button per screen, bottom center (GDD §8).
	theme.set_type_variation("PrimaryButton", "Button")
	_style_button(theme, "PrimaryButton", UiPalette.PRIMARY, UiPalette.PRIMARY_TEXT,
			UiPalette.PRIMARY_EDGE, UiPalette.PRIMARY_EDGE)
	_add_ghost_button(theme)
	# A list row or card that is a button: dark enough for its dim second line to stay readable.
	theme.set_type_variation("CardButton", "Button")
	_style_button(theme, "CardButton", UiPalette.PANEL_LIGHT, UiPalette.TEXT)
	_add_gold_trim(theme, "CardButton")
	_add_nav_button(theme)
	_add_round_button(theme)


## A gold trim around a hovered or selected button.
static func _add_gold_trim(theme: Theme, type: String) -> void:
	for state in ["hover", "pressed", "hover_pressed"]:
		var box: StyleBoxFlat = theme.get_stylebox(state, type).duplicate()
		var lower := box.border_width_bottom
		box.border_color = UiPalette.FRAME
		box.set_border_width_all(BORDER)
		box.border_width_bottom = maxi(lower, BORDER)
		theme.set_stylebox(state, type, box)


## A switch row: green while on.
static func _add_toggle(theme: Theme) -> void:
	for state in ["pressed", "hover_pressed"]:
		var box: StyleBoxFlat = theme.get_stylebox(state, "Button").duplicate()
		box.bg_color = UiPalette.CONFIRM
		theme.set_stylebox(state, "CheckButton", box)


## A round icon button of a side menu: a panel with a gold trim.
static func _add_round_button(theme: Theme) -> void:
	theme.set_type_variation("RoundButton", "Button")
	_style_button(theme, "RoundButton", UiPalette.PANEL, UiPalette.TEXT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxFlat = theme.get_stylebox(state, "RoundButton")
		box.set_corner_radius_all(ROUND_RADIUS)
		box.border_color = UiPalette.FRAME
		box.set_border_width_all(BORDER)
		box.set_content_margin_all(8)


## Narrow tab of the navigation bar: small text, and the current tab (pressed) in the main color.
static func _add_nav_button(theme: Theme) -> void:
	theme.set_type_variation("NavButton", "Button")
	_style_button(theme, "NavButton", UiPalette.PANEL_LIGHT, UiPalette.TEXT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := theme.get_stylebox(state, "NavButton")
		box.content_margin_left = NAV_MARGIN_H
		box.content_margin_right = NAV_MARGIN_H
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, "NavButton", UiPalette.PRIMARY_TEXT)
	for state in ["pressed", "hover_pressed"]:
		(theme.get_stylebox(state, "NavButton") as StyleBoxFlat).bg_color = UiPalette.PRIMARY
	theme.set_font_size("font_size", "NavButton", FONT_SIZE_SMALL)
	theme.set_constant("outline_size", "NavButton", 0)


static func _style_button(theme: Theme, type: String, fill: Color, text: Color,
		edge: Color = UiPalette.EDGE, stroke: Color = UiPalette.OUTLINE) -> void:
	var normal := _button_box(fill, edge, true)
	var pressed := _button_box(fill, edge, false)
	var disabled := _button_box(UiPalette.PANEL, UiPalette.EDGE, true)
	for box: StyleBoxFlat in [normal, pressed, disabled]:
		box.shadow_color = stroke
	theme.set_stylebox("normal", type, normal)
	theme.set_stylebox("hover", type, normal)
	theme.set_stylebox("pressed", type, pressed)
	theme.set_stylebox("hover_pressed", type, pressed)
	theme.set_stylebox("disabled", type, disabled)
	theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(state, type, text)
	theme.set_color("font_disabled_color", type, UiPalette.TEXT_DIM)
	# A dark label needs no stroke around it.
	_outline(theme, type, TEXT_OUTLINE if text.get_luminance() > 0.5 else 0, stroke)


## A quiet action: no fill, a thin border.
static func _add_ghost_button(theme: Theme) -> void:
	theme.set_type_variation("GhostButton", "Button")
	_style_button(theme, "GhostButton", Color.TRANSPARENT, UiPalette.TEXT_DIM, UiPalette.MUTED)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxFlat = theme.get_stylebox(state, "GhostButton")
		box.bg_color = Color.TRANSPARENT
		box.border_color = UiPalette.MUTED
		box.set_border_width_all(BORDER)
		box.shadow_size = 0


static func _add_panels(theme: Theme) -> void:
	var panel := _frame_box(UiPalette.PANEL, UiPalette.FRAME, RADIUS)
	panel.shadow_color = Color(UiPalette.FRAME, 0.2)
	panel.shadow_size = GLOW_SIZE
	theme.set_stylebox("panel", "Panel", panel)
	theme.set_stylebox("panel", "PanelContainer", panel)


static func _add_bars(theme: Theme) -> void:
	theme.set_stylebox("background", "ProgressBar", _flat(UiPalette.PANEL_LIGHT))
	theme.set_stylebox("fill", "ProgressBar", _flat(UiPalette.HP))
	theme.set_constant("outline_size", "ProgressBar", 0)
	theme.set_type_variation("HpBar", "ProgressBar")
	theme.set_stylebox("fill", "HpBar", _flat(UiPalette.HP))
	theme.set_type_variation("EnergyBar", "ProgressBar")
	theme.set_stylebox("fill", "EnergyBar", _flat(UiPalette.ENERGY))
	theme.set_type_variation("ReadyBar", "ProgressBar")
	theme.set_stylebox("fill", "ReadyBar", _flat(UiPalette.GOLD))


static func _flat(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(4)
	return box


static func _add_scrollbars(theme: Theme) -> void:
	for type: String in ["VScrollBar", "HScrollBar"]:
		var track := StyleBoxEmpty.new()
		# The track gives the bar its width.
		if type == "VScrollBar":
			track.content_margin_left = SCROLL_WIDTH / 2.0
			track.content_margin_right = SCROLL_WIDTH / 2.0
		else:
			track.content_margin_top = SCROLL_WIDTH / 2.0
			track.content_margin_bottom = SCROLL_WIDTH / 2.0
		theme.set_stylebox("scroll", type, track)
		theme.set_stylebox("scroll_focus", type, track)
		for state: Array in [["grabber", UiPalette.FRAME], ["grabber_highlight", UiPalette.GOLD],
				["grabber_pressed", UiPalette.GOLD]]:
			var grabber := StyleBoxFlat.new()
			grabber.bg_color = state[1]
			grabber.set_corner_radius_all(roundi(SCROLL_WIDTH / 2.0))
			# The margins give the bar its width.
			grabber.set_content_margin_all(SCROLL_WIDTH / 2.0)
			theme.set_stylebox(state[0], type, grabber)


## An `OptionButton` is a chunky button; its list a rounded panel with tall rows, the choice marked
## by a gold dot.
static func _add_dropdowns(theme: Theme) -> void:
	_style_button(theme, "OptionButton", UiPalette.PANEL_LIGHT, UiPalette.TEXT)
	_add_gold_trim(theme, "OptionButton")
	theme.set_constant("arrow_margin", "OptionButton", CONTENT_MARGIN_H)
	var panel := _frame_box(UiPalette.PANEL, UiPalette.FRAME, RADIUS)
	panel.set_content_margin_all(CONTENT_MARGIN_V)
	theme.set_stylebox("panel", "PopupMenu", panel)
	theme.set_stylebox("hover", "PopupMenu", _flat(UiPalette.PANEL_LIGHT))
	theme.set_color("font_color", "PopupMenu", UiPalette.TEXT)
	theme.set_color("font_hover_color", "PopupMenu", UiPalette.GOLD)
	theme.set_color("font_disabled_color", "PopupMenu", UiPalette.TEXT_DIM)
	theme.set_constant("v_separation", "PopupMenu", MENU_ROW - MENU_LINE)
	theme.set_constant("item_start_padding", "PopupMenu", CONTENT_MARGIN_H)
	theme.set_constant("item_end_padding", "PopupMenu", CONTENT_MARGIN_H)
	for icon: Array in [["radio_checked", "on"], ["radio_unchecked", "off"],
			["checked", "on"], ["unchecked", "off"]]:
		if ResourceLoader.exists(MENU_MARK % icon[1]):
			theme.set_icon(icon[0], "PopupMenu", load(MENU_MARK % icon[1]))


## The variations of the UI kit: ornate panel, card, chip, badge, section header.
static func _add_kit(theme: Theme) -> void:
	theme.set_type_variation("OrnatePanel", "PanelContainer")
	var ornate := _frame_box(UiPalette.PANEL, UiPalette.FRAME, RADIUS)
	ornate.shadow_color = Color(UiPalette.FRAME, 0.35)
	ornate.shadow_size = GLOW_SIZE
	theme.set_stylebox("panel", "OrnatePanel", ornate)
	theme.set_type_variation("Card", "PanelContainer")
	theme.set_stylebox("panel", "Card", _frame_box(UiPalette.PANEL_LIGHT, UiPalette.EDGE, RADIUS))
	theme.set_type_variation("Chip", "PanelContainer")
	var chip := _frame_box(UiPalette.BACKGROUND, UiPalette.MUTED, CHIP_RADIUS)
	chip.content_margin_top = 4
	chip.content_margin_bottom = 4
	theme.set_stylebox("panel", "Chip", chip)
	theme.set_type_variation("Badge", "PanelContainer")
	var badge := _frame_box(UiPalette.DANGER, UiPalette.PARCHMENT, CHIP_RADIUS)
	badge.set_content_margin_all(4)
	theme.set_stylebox("panel", "Badge", badge)
	theme.set_type_variation("BadgeLabel", "Label")
	theme.set_font_size("font_size", "BadgeLabel", FONT_SIZE_SMALL)
	theme.set_color("font_color", "BadgeLabel", UiPalette.PARCHMENT)
	theme.set_type_variation("SectionLabel", "Label")
	theme.set_color("font_color", "SectionLabel", UiPalette.PARCHMENT)
	_outline(theme, "SectionLabel", TEXT_OUTLINE)
	_add_rows(theme)
	var line := StyleBoxLine.new()
	line.color = UiPalette.FRAME
	theme.set_stylebox("separator", "HSeparator", line)


## A chunky rounded button; raised, it shows a darker lower edge that a press takes away.
static func _button_box(fill: Color, edge: Color, raised: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_corner_radius_all(RADIUS)
	box.border_width_bottom = EDGE_SIZE if raised else 0
	# A shadow with no offset draws the dark stroke all around.
	box.shadow_color = UiPalette.OUTLINE
	box.shadow_size = BUTTON_OUTLINE
	box.content_margin_left = CONTENT_MARGIN_H
	box.content_margin_right = CONTENT_MARGIN_H
	box.content_margin_top = CONTENT_MARGIN_V + (0 if raised else PRESS_OFFSET)
	box.content_margin_bottom = CONTENT_MARGIN_V + (PRESS_OFFSET if raised else 0)
	return box


static func _frame_box(fill: Color, border: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(BORDER)
	box.set_corner_radius_all(radius)
	box.content_margin_left = CONTENT_MARGIN_H
	box.content_margin_right = CONTENT_MARGIN_H
	box.content_margin_top = CONTENT_MARGIN_V
	box.content_margin_bottom = CONTENT_MARGIN_V
	return box


## The header banner, the label and value cells of a row, and the round alert badge.
static func _add_rows(theme: Theme) -> void:
	theme.set_type_variation("Banner", "PanelContainer")
	var banner := _frame_box(UiPalette.PRIMARY, UiPalette.FRAME, RADIUS)
	banner.shadow_color = UiPalette.OUTLINE
	banner.shadow_size = BUTTON_OUTLINE
	theme.set_stylebox("panel", "Banner", banner)
	theme.set_type_variation("BannerLabel", "Label")
	theme.set_color("font_color", "BannerLabel", UiPalette.PRIMARY_TEXT)
	_outline(theme, "BannerLabel", 0)
	theme.set_type_variation("LabelCell", "PanelContainer")
	theme.set_stylebox("panel", "LabelCell",
			_frame_box(UiPalette.BACKGROUND, UiPalette.FRAME, RADIUS))
	theme.set_type_variation("AlertBadge", "PanelContainer")
	var alert := _frame_box(UiPalette.DANGER, UiPalette.PARCHMENT, CHIP_RADIUS)
	alert.set_content_margin_all(2)
	theme.set_stylebox("panel", "AlertBadge", alert)


static func _outline(theme: Theme, type: String, size: int,
		color: Color = UiPalette.OUTLINE) -> void:
	theme.set_color("font_outline_color", type, color)
	theme.set_constant("outline_size", type, size)
