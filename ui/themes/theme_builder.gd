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
## The wood interface kit (#848), at twice the size of its art (`tools/art/build_ui_kit.gd`).
const KIT := "res://assets/sprites/ui/kit/%s.png"
const KNOB := "res://assets/sprites/ui/kit/knob.png"
const KIT_MARGIN := 20
const GROOVE := 16
const BAR_MARGIN := 2
## Half of the lower edge of a button (2 px): the face sits this much higher than the box.
const EDGE_HALF := 1
## A pressed button's content goes down this far.
const PRESS_OFFSET := 2
## The same two for a card that is a button: its art keeps the 8 px edge of the panels.
const CARD_EDGE_HALF := 4
const CARD_PRESS_OFFSET := 6
## The label of the selected tab, segment or bottom bar entry (#931).
const SELECTED_TEXT := Color("f3cf8a")
const HOVER_TINT := Color(1.1, 1.1, 1.1)
## Strong enough to turn the dark plate green.
const CONFIRM_TINT := Color(0.9, 2.4, 1.0)
const SELECTED_TINT := Color(1.35, 1.2, 0.9)
const DISABLED_TINT := Color(0.75, 0.75, 0.75)
## Dark strokes around text so that it reads on any background.
const TEXT_OUTLINE := 4
const SMALL_TEXT_OUTLINE := 2

const CONTENT_MARGIN_H := 12
const CONTENT_MARGIN_V := 8
## The rim of a card is 6 px: its words stay 6 px inside it.
const CARD_MARGIN := 12
## Where height is counted (the profile holds without scrolling).
const TIGHT_MARGIN := 10
const TIGHT_MARGIN_V := 5
const NARROW_MARGIN := 6
## Text on parchment and on stone (docs/art/ui_kit).
const INK := Color("4a2c1c")
const STONE_TEXT := Color("e8edff")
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
	_add_materials(theme)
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
	_style_button(theme, "Button", "button_secondary", UiPalette.TEXT)
	_add_toggle(theme)
	theme.set_type_variation("ConfirmButton", "Button")
	_style_button(theme, "ConfirmButton", "button_secondary", UiPalette.TEXT, CONFIRM_TINT)
	theme.set_type_variation("DangerButton", "Button")
	_style_button(theme, "DangerButton", "button_danger", UiPalette.TEXT)
	# One main button per screen, bottom center (GDD §8), its label in the title font.
	theme.set_type_variation("PrimaryButton", "Button")
	_style_button(theme, "PrimaryButton", "button_primary", UiPalette.PRIMARY_TEXT)
	theme.set_font("font", "PrimaryButton", _title_font())
	theme.set_font_size("font_size", "PrimaryButton", TITLE_FONT_GRID)
	_add_selected_button(theme)
	_add_ghost_button(theme)
	_add_camp_button(theme)
	_add_card_button(theme)
	_add_nav_button(theme)
	_add_segment_button(theme)
	_add_round_button(theme)


## A switch row: the wood switch of the kit.
static func _add_toggle(theme: Theme) -> void:
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		theme.set_stylebox(state, "CheckButton", StyleBoxEmpty.new())
	for icon: Array in [["checked", "switch_on"], ["unchecked", "switch_off"],
			["checked_disabled", "switch_on"], ["unchecked_disabled", "switch_off"]]:
		theme.set_icon(icon[0], "CheckButton", load(KIT % icon[1]))
	theme.set_stylebox("focus", "CheckButton", _focus_box())


## A round icon button of a side menu.
static func _add_round_button(theme: Theme) -> void:
	theme.set_type_variation("RoundButton", "Button")
	_style_button(theme, "RoundButton", "button_secondary", UiPalette.TEXT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box: StyleBoxTexture = theme.get_stylebox(state, "RoundButton")
		box.content_margin_left = 8
		box.content_margin_right = 8


## A wood label standing in the camp (#931).
static func _add_camp_button(theme: Theme) -> void:
	theme.set_type_variation("CampButton", "Button")
	_style_button(theme, "CampButton", "button_label", UiPalette.TEXT)


## Narrow tab or segment: small text, no frame, and the current one (pressed) framed.
static func _add_nav_button(theme: Theme) -> void:
	theme.set_type_variation("NavButton", "Button")
	_style_button(theme, "NavButton", "tab", UiPalette.TEXT)
	for state: String in ["pressed", "hover_pressed"]:
		theme.set_stylebox(state, "NavButton", _button_box("tab_selected", true))
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := theme.get_stylebox(state, "NavButton")
		box.content_margin_left = NAV_MARGIN_H
		box.content_margin_right = NAV_MARGIN_H
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, "NavButton", SELECTED_TEXT)
	theme.set_font_size("font_size", "NavButton", FONT_SIZE_SMALL)
	theme.set_constant("outline_size", "NavButton", 0)


## One choice of a few side by side (settings): the current one is filled with amber.
static func _add_segment_button(theme: Theme) -> void:
	theme.set_type_variation("SegmentButton", "Button")
	_style_button(theme, "SegmentButton", "tab", UiPalette.TEXT)
	for state: String in ["pressed", "hover_pressed"]:
		theme.set_stylebox(state, "SegmentButton", _button_box("button_primary", true))
		theme.set_color("font_%s_color" % state, "SegmentButton", UiPalette.PRIMARY_TEXT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := theme.get_stylebox(state, "SegmentButton")
		box.content_margin_left = NAV_MARGIN_H
		box.content_margin_right = NAV_MARGIN_H
	theme.set_constant("outline_size", "SegmentButton", 0)


## The six states of a button in the kit's `art`; the pressed picture moves the content down.
static func _style_button(theme: Theme, type: String, art: String, text: Color,
		tint: Color = Color.WHITE) -> void:
	var pressed_art := art + "_pressed"
	if not ResourceLoader.exists(KIT % pressed_art):
		pressed_art = art
	var normal := _button_box(art, true, tint)
	var pressed := _button_box(pressed_art, false, tint)
	theme.set_stylebox("normal", type, normal)
	theme.set_stylebox("hover", type, _button_box(art, true, tint * HOVER_TINT))
	theme.set_stylebox("pressed", type, pressed)
	theme.set_stylebox("hover_pressed", type, pressed)
	theme.set_stylebox("disabled", type, _button_box("button_disabled", true))
	theme.set_stylebox("focus", type, _focus_box())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(state, type, text)
	theme.set_color("font_disabled_color", type, UiPalette.TEXT_DIM)
	# A dark label needs no stroke around it.
	_outline(theme, type, TEXT_OUTLINE if text.get_luminance() > 0.5 else 0)


## The current tab, segment or filter (#932): framed, never the honey of the main button.
static func _add_selected_button(theme: Theme) -> void:
	theme.set_type_variation("SelectedButton", "Button")
	_style_button(theme, "SelectedButton", "tab", SELECTED_TEXT)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		theme.set_stylebox(state, "SelectedButton", _button_box("tab_selected", true))


## A quiet action: no frame until it is pressed.
static func _add_ghost_button(theme: Theme) -> void:
	theme.set_type_variation("GhostButton", "Button")
	_style_button(theme, "GhostButton", "tab", UiPalette.TEXT)
	for state: String in ["pressed", "hover_pressed"]:
		theme.set_stylebox(state, "GhostButton", _button_box("tab_selected", false))


## A list row or card that is a button: dark enough for its dim second line to stay readable.
static func _add_card_button(theme: Theme) -> void:
	theme.set_type_variation("CardButton", "Button")
	_style_button(theme, "CardButton", "card", UiPalette.TEXT)
	theme.set_stylebox("normal", "CardButton", _card_state(true))
	theme.set_stylebox("hover", "CardButton", _card_state(true, HOVER_TINT))
	for state: String in ["pressed", "hover_pressed"]:
		theme.set_stylebox(state, "CardButton", _card_state(false, SELECTED_TINT))
	theme.set_stylebox("disabled", "CardButton", _card_state(true, DISABLED_TINT))


static func _card_state(raised: bool, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var box := _box("card", tint)
	var shift := -CARD_EDGE_HALF if raised else CARD_PRESS_OFFSET - CARD_EDGE_HALF
	box.content_margin_top = CONTENT_MARGIN_V + shift
	box.content_margin_bottom = CONTENT_MARGIN_V - shift
	return box


static func _add_panels(theme: Theme) -> void:
	theme.set_stylebox("panel", "Panel", _box("panel"))
	theme.set_stylebox("panel", "PanelContainer", _box("panel"))


static func _add_bars(theme: Theme) -> void:
	theme.set_stylebox("background", "ProgressBar", _bar("bar_back"))
	theme.set_stylebox("fill", "ProgressBar", _bar("bar_hp"))
	theme.set_constant("outline_size", "ProgressBar", 0)
	for kind: Array in [["HpBar", "bar_hp"], ["EnergyBar", "bar_energy"], ["ReadyBar", "bar_ready"]]:
		theme.set_type_variation(kind[0], "ProgressBar")
		theme.set_stylebox("fill", kind[0], _bar(kind[1]))
	theme.set_stylebox("slider", "HSlider", _groove("slider_back"))
	theme.set_stylebox("grabber_area", "HSlider", _groove("slider_fill"))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _groove("slider_fill"))
	for icon: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		theme.set_icon(icon, "HSlider", load(KNOB))


## The groove of a slider, 16 px high with round ends.
static func _groove(art: String) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(KIT % art)
	box.texture_margin_left = GROOVE / 2.0
	box.texture_margin_right = GROOVE / 2.0
	box.content_margin_top = GROOVE / 2.0
	box.content_margin_bottom = GROOVE / 2.0
	return box


static func _bar(art: String, height := 0) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(KIT % art)
	box.set_texture_margin_all(BAR_MARGIN)
	box.content_margin_left = 0
	box.content_margin_right = 0
	box.content_margin_top = height
	box.content_margin_bottom = height
	return box


## A nine-slice of the kit, its edges and centre repeated, never stretched.
static func _box(art: String, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(KIT % art)
	box.set_texture_margin_all(KIT_MARGIN)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.modulate_color = tint
	# The colour of its face, for what has to stand out on it (`LongPressButton`).
	var face := box.texture.get_image().get_pixel(KIT_MARGIN + 4, KIT_MARGIN + 4) * tint
	# A frameless tab shows what is behind it.
	box.set_meta(&"face", Color(face, 1.0) if face.a > 0.0 else UiPalette.BACKGROUND)
	box.content_margin_left = CONTENT_MARGIN_H
	box.content_margin_right = CONTENT_MARGIN_H
	box.content_margin_top = CONTENT_MARGIN_V
	box.content_margin_bottom = CONTENT_MARGIN_V
	return box


## A button stands on a lower edge: its content sits on the face, and goes down with the press.
static func _button_box(art: String, raised: bool, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var box := _box(art, tint)
	# The frame and lower edge of a light button, thinner than a card's (`HoldFillBox`).
	box.set_meta(&"frame", 2.0)
	box.set_meta(&"edge", 4.0)
	var shift := -EDGE_HALF if raised else PRESS_OFFSET - EDGE_HALF
	box.content_margin_top = CONTENT_MARGIN_V + shift
	box.content_margin_bottom = CONTENT_MARGIN_V - shift
	return box


static func _focus_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = UiPalette.GOLD
	box.set_border_width_all(BORDER)
	box.set_corner_radius_all(RADIUS)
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
	_style_button(theme, "OptionButton", "button_secondary", UiPalette.TEXT)
	theme.set_constant("arrow_margin", "OptionButton", CONTENT_MARGIN_H)
	var panel := _box("panel")
	panel.set_content_margin_all(CONTENT_MARGIN_V)
	theme.set_stylebox("panel", "PopupMenu", panel)
	theme.set_stylebox("hover", "PopupMenu", _box("card"))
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
	theme.set_stylebox("panel", "OrnatePanel", _box("panel"))
	theme.set_type_variation("Card", "PanelContainer")
	theme.set_stylebox("panel", "Card", _card_box("card", CARD_MARGIN))
	theme.set_stylebox("panel", "TooltipPanel", _box("card"))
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


## A card of the kit with `margin` around what it holds.
static func _card_box(art: String, margin: int, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var box := _box(art, tint)
	box.set_content_margin_all(margin)
	return box


static func _panel_variation(theme: Theme, type: String, box: StyleBox) -> void:
	theme.set_type_variation(type, "PanelContainer")
	theme.set_stylebox("panel", type, box)


## The other blocks screens are made of, and the parchment (what is read) and stone (the Mist)
## materials. Screens pick one of these rather than building a box.
static func _add_materials(theme: Theme) -> void:
	var tight := _card_box("card", TIGHT_MARGIN)
	tight.content_margin_top = TIGHT_MARGIN_V
	tight.content_margin_bottom = TIGHT_MARGIN_V
	_panel_variation(theme, "TightCard", tight)
	# Three captured monsters side by side.
	_panel_variation(theme, "SlimCard", _card_box("card", NARROW_MARGIN))
	_panel_variation(theme, "HighlightCard", _card_box("card", CARD_MARGIN, SELECTED_TINT))
	# A thin band behind one line of choices.
	_panel_variation(theme, "Strip", _card_box("card", 2))
	for plate: Array in [["Plate", "slot"], ["AmberPlate", "button_primary"]]:
		var box := _card_box(plate[1], 4)
		box.content_margin_left = 1
		box.content_margin_right = 1
		_panel_variation(theme, plate[0], box)
	# The plain ground of a page laid over a screen: not a block, so no rim.
	var ground := StyleBoxFlat.new()
	ground.bg_color = UiPalette.BACKGROUND
	ground.set_content_margin_all(0)
	_panel_variation(theme, "Backdrop", ground)
	var page: StyleBoxFlat = ground.duplicate()
	page.set_content_margin_all(CONTENT_MARGIN_H)
	_panel_variation(theme, "PageBackdrop", page)
	for material: Array in [["Parchment", "parchment", INK], ["Stone", "stone", STONE_TEXT]]:
		_panel_variation(theme, material[0], _card_box(material[1] + "_panel", CARD_MARGIN))
		_panel_variation(theme, material[0] + "Card", _card_box(material[1] + "_card", CARD_MARGIN))
		var label: String = material[0] + "Label"
		theme.set_type_variation(label, "Label")
		theme.set_color("font_color", label, material[2])
		theme.set_constant("outline_size", label, 0)
		_style_button(theme, material[0] + "Button", material[1] + "_button_secondary", material[2])
		theme.set_type_variation(material[0] + "Button", "Button")
		theme.set_stylebox("disabled", material[0] + "Button",
				_button_box(material[1] + "_button_disabled", true))
	theme.set_type_variation("AmberBar", "ProgressBar")
	theme.set_stylebox("fill", "AmberBar", _bar("bar_amber"))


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
	# The title plate.
	theme.set_stylebox("panel", "Banner", _box("panel"))
	theme.set_type_variation("BannerLabel", "Label")
	theme.set_color("font_color", "BannerLabel", UiPalette.GOLD)
	_outline(theme, "BannerLabel", SMALL_TEXT_OUTLINE)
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
