class_name UiThemeBuilder
extends RefCounted
## Builds the game's Godot theme from UiPalette, the two pixel fonts and the Kenney Pixel UI Pack
## 9-slice textures. `ui/themes/main_theme.tres` is generated from it by
## `ui/themes/build_theme.gd` (see ui/themes/README.md): edit this file, not the .tres.

const FONT_PATH := "res://assets/fonts/PixelifySans.ttf"
const TITLE_FONT_PATH := "res://assets/fonts/Alagard.ttf"
const PANEL_TEXTURE_PATH := "res://assets/sprites/ui/kenney_panel.png"
const PANEL_PRESSED_TEXTURE_PATH := "res://assets/sprites/ui/kenney_panel_pressed.png"

## Font sizes, in virtual pixels (360×640 viewport ≈ dp on a phone). Never below 12.
const FONT_SIZE_SMALL := 13
const FONT_SIZE_DEFAULT := 16
## Alagard is crisp at multiples of its grid only.
const TITLE_FONT_GRID := 16
const FONT_SIZE_TITLE := 32

## Pixel sizes of the Kenney 9-slice borders (48×48 textures). The raised texture has
## a 3 px drop shadow at the bottom; the pressed one has none.
const SLICE_MARGIN := 4
const SLICE_MARGIN_RAISED_BOTTOM := 7
const PRESS_OFFSET := 3

const CONTENT_MARGIN_H := 12
const CONTENT_MARGIN_V := 8
const NAV_MARGIN_H := 2


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = load(FONT_PATH)
	theme.default_font_size = FONT_SIZE_DEFAULT

	_add_labels(theme)
	_add_buttons(theme)
	_add_panels(theme)
	_add_bars(theme)
	return theme


static func _add_labels(theme: Theme) -> void:
	theme.set_color("font_color", "Label", UiPalette.TEXT)
	theme.set_type_variation("SmallLabel", "Label")
	theme.set_font_size("font_size", "SmallLabel", FONT_SIZE_SMALL)
	theme.set_color("font_color", "SmallLabel", UiPalette.TEXT_DIM)
	theme.set_type_variation("TitleLabel", "Label")
	theme.set_font_size("font_size", "TitleLabel", FONT_SIZE_TITLE)
	theme.set_font("font", "TitleLabel", _title_font())


static func _title_font() -> FontVariation:
	var font := FontVariation.new()
	font.base_font = load(TITLE_FONT_PATH)
	font.fallbacks = [load(FONT_PATH)]
	return font


static func _add_buttons(theme: Theme) -> void:
	_style_button(theme, "Button", UiPalette.PANEL_LIGHT, UiPalette.TEXT)
	# One main button per screen, bottom center (GDD §8).
	theme.set_type_variation("PrimaryButton", "Button")
	_style_button(theme, "PrimaryButton", UiPalette.PRIMARY, UiPalette.PRIMARY_TEXT)
	_add_nav_button(theme)


## Narrow tab of the navigation bar: small text, and the current tab (pressed) in the main color.
static func _add_nav_button(theme: Theme) -> void:
	theme.set_type_variation("NavButton", "Button")
	_style_button(theme, "NavButton", UiPalette.PANEL_LIGHT, UiPalette.TEXT)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := theme.get_stylebox(state, "NavButton")
		box.content_margin_left = NAV_MARGIN_H
		box.content_margin_right = NAV_MARGIN_H
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		theme.set_color(state, "NavButton", UiPalette.PRIMARY)
	theme.set_font_size("font_size", "NavButton", FONT_SIZE_SMALL)


static func _style_button(theme: Theme, type: String, fill: Color, text: Color) -> void:
	var normal := _slice(PANEL_TEXTURE_PATH, fill, true)
	var pressed := _slice(PANEL_PRESSED_TEXTURE_PATH, fill, false)
	pressed.content_margin_top += PRESS_OFFSET
	var disabled := _slice(PANEL_TEXTURE_PATH, UiPalette.PANEL, true)
	theme.set_stylebox("normal", type, normal)
	theme.set_stylebox("hover", type, normal)
	theme.set_stylebox("pressed", type, pressed)
	theme.set_stylebox("hover_pressed", type, pressed)
	theme.set_stylebox("disabled", type, disabled)
	theme.set_stylebox("focus", type, StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		theme.set_color(state, type, text)
	theme.set_color("font_disabled_color", type, UiPalette.TEXT_DIM)


static func _add_panels(theme: Theme) -> void:
	var panel := _slice(PANEL_TEXTURE_PATH, UiPalette.PANEL, true)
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


static func _slice(texture_path: String, color: Color, raised: bool) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(texture_path)
	box.modulate_color = color
	box.texture_margin_left = SLICE_MARGIN
	box.texture_margin_top = SLICE_MARGIN
	box.texture_margin_right = SLICE_MARGIN
	box.texture_margin_bottom = SLICE_MARGIN_RAISED_BOTTOM if raised else SLICE_MARGIN
	box.content_margin_left = CONTENT_MARGIN_H
	box.content_margin_right = CONTENT_MARGIN_H
	box.content_margin_top = CONTENT_MARGIN_V
	box.content_margin_bottom = CONTENT_MARGIN_V + (SLICE_MARGIN_RAISED_BOTTOM - SLICE_MARGIN if raised else 0)
	return box


static func _flat(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	return box
