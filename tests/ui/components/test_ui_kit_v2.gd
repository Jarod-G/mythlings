extends GutTest
## E10-11: chunky jewel buttons, outlined text with enough contrast, banner, label and value rows
## and the alert badge.

const BUTTONS: Array[String] = ["Button", "PrimaryButton", "ConfirmButton", "DangerButton",
		"NavButton"]

var _theme: Theme
var _frame: Control


func before_each() -> void:
	_theme = load("res://ui/themes/main_theme.tres")
	_frame = Control.new()
	_frame.size = Vector2(360, 640)
	_frame.theme = _theme
	add_child_autofree(_frame)


## WCAG contrast ratio of two opaque colors.
func _contrast(a: Color, b: Color) -> float:
	var light := maxf(_luminance(a), _luminance(b))
	var dark := minf(_luminance(a), _luminance(b))
	return (light + 0.05) / (dark + 0.05)


func _luminance(color: Color) -> float:
	var linear := color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b


func test_every_button_is_chunky_and_readable() -> void:
	var fills := {}
	for type in BUTTONS:
		var normal: StyleBoxFlat = _theme.get_stylebox("normal", type)
		var pressed: StyleBoxFlat = _theme.get_stylebox("pressed", type)
		assert_gt(normal.shadow_size, 0, type + " outline")
		assert_gt(normal.border_width_bottom, pressed.border_width_bottom, type + " depth")
		assert_gt(pressed.content_margin_top, normal.content_margin_top, type + " shifts down")
		# A light label reads against its dark stroke, a dark one against its fill.
		var text := _theme.get_color("font_color", type)
		var stroke := _theme.get_constant("outline_size", type)
		var behind := _theme.get_color("font_outline_color", type) if stroke > 0 else normal.bg_color
		assert_gte(_contrast(text, behind), 4.5, type)
		fills[normal.bg_color.to_html(false)] = true
	assert_gte(fills.size(), 4, "primary, confirm, danger and tabs differ")


func test_labels_are_outlined_and_contrast_with_panels() -> void:
	for type: String in ["Label", "SmallLabel", "TitleLabel", "SectionLabel"]:
		assert_gt(_theme.get_constant("outline_size", type), 0, type)
	for background: Color in [UiPalette.PANEL, UiPalette.BACKGROUND, UiPalette.PANEL_LIGHT]:
		assert_gte(_contrast(UiPalette.TEXT, background), 4.5, background.to_html(false))
		assert_gte(_contrast(UiPalette.GOLD, background), 4.5, background.to_html(false))
		assert_gte(_contrast(UiPalette.TEXT_DIM, background), 4.5, background.to_html(false))
	assert_gte(_contrast(UiPalette.PRIMARY_TEXT, UiPalette.PRIMARY), 4.5, "banner")


func test_a_banner_shows_its_title() -> void:
	var banner := HeaderBanner.new()
	_frame.add_child(banner)
	banner.set_title("Réglages")
	assert_eq(banner.get_title(), "Réglages")
	assert_eq(banner.theme_type_variation, &"Banner")


func test_a_row_holds_a_label_and_its_value() -> void:
	var value := Button.new()
	var row := LabelValueRow.new()
	_frame.add_child(row)
	row.setup("Nom", value)
	assert_eq(row.get_label_text(), "Nom")
	assert_eq(value.get_parent(), row)
	assert_gt(value.size_flags_horizontal & Control.SIZE_EXPAND, 0)


func test_an_alert_badge_is_a_round_exclamation_mark() -> void:
	var badge := Badge.new()
	_frame.add_child(badge)
	badge.show_alert()
	await wait_process_frames(2)
	assert_eq(badge.get_text(), "!")
	assert_almost_eq(badge.size.x, badge.size.y, 1.0)


func test_the_settings_show_the_name_in_a_row() -> void:
	var home: HomeScreen = load("res://scenes/home/home_screen.tscn").instantiate()
	_frame.add_child(home)
	assert_false(home.get_name_button().is_visible_in_tree())
	home.show_player_name("Lune")
	home.get_settings_button().pressed.emit()
	await wait_process_frames(2)
	assert_true(home.get_name_button().is_visible_in_tree())
	assert_eq(home.get_name_button().text, "Lune")
	assert_eq(home.find_children("*", "HeaderBanner", true, false).size(), 1)
	var row: LabelValueRow = home.get_name_button().get_parent()
	assert_eq(row.get_label_text(), tr("ui.name.label"))


## A list row keeps its dim second line and its gold status readable.
func test_card_buttons_keep_dim_and_gold_text_readable() -> void:
	var normal: StyleBoxFlat = _theme.get_stylebox("normal", "CardButton")
	for color: Color in [UiPalette.TEXT, UiPalette.TEXT_DIM, UiPalette.GOLD]:
		assert_gte(_contrast(color, normal.bg_color), 4.5, color.to_html(false))


func test_green_is_only_for_confirming_and_toggles_on() -> void:
	for type: String in ["Button", "CardButton"]:
		var normal: StyleBoxFlat = _theme.get_stylebox("normal", type)
		assert_eq(normal.bg_color, UiPalette.PANEL_LIGHT, type)
		for state: String in ["hover", "pressed"]:
			var selected: StyleBoxFlat = _theme.get_stylebox(state, type)
			assert_eq(selected.bg_color, UiPalette.PANEL_LIGHT, "%s %s" % [type, state])
			assert_eq(selected.border_color, UiPalette.FRAME, "%s %s" % [type, state])
	var on: StyleBoxFlat = _theme.get_stylebox("pressed", "CheckButton")
	assert_eq(on.bg_color, UiPalette.CONFIRM)
	var confirm: StyleBoxFlat = _theme.get_stylebox("normal", "ConfirmButton")
	assert_eq(confirm.bg_color, UiPalette.CONFIRM)
