extends GutTest
## Style guide (E8-1): palette, font and generated theme.

const THEME_PATH := "res://ui/themes/main_theme.tres"
const FRENCH := "éèêëàâîïôùûüçœÉÈÊÀÇŒÔÎ«»’"
const ELEMENT_IDS := ["flame", "tide", "sylve", "rock", "storm", "frost", "light", "mist"]


func test_one_reserved_color_per_element() -> void:
	assert_eq(UiPalette.ELEMENTS.size(), 8)
	for element_id in ELEMENT_IDS:
		assert_true(UiPalette.ELEMENTS.has(element_id), "missing element %s" % element_id)
	var distinct := {}
	for color in UiPalette.ELEMENTS.values():
		distinct[color.to_html(false)] = true
	assert_eq(distinct.size(), 8, "element colors must all differ")


func test_every_color_comes_from_the_palette() -> void:
	var colors: Array = UiPalette.ELEMENTS.values() + UiPalette.UI.values()
	for color in colors:
		var hex: String = color.to_html(false)
		assert_true(hex in UiPalette.SOURCE or hex in UiPalette.PALETTE_A, "%s is in no palette" % hex)


func test_element_colors_are_used_for_nothing_else() -> void:
	for ui_color in UiPalette.UI.values():
		for element_color in UiPalette.ELEMENTS.values():
			assert_ne(ui_color, element_color, "UI color %s is an element color" % ui_color.to_html(false))


func test_unknown_element_is_visible_and_not_a_palette_color() -> void:
	assert_does_not_have(UiPalette.SOURCE, UiPalette.element("unknown").to_html(false))


func test_font_sizes_never_below_12() -> void:
	assert_gte(UiThemeBuilder.FONT_SIZE_SMALL, 12)
	assert_gte(UiThemeBuilder.FONT_SIZE_DEFAULT, 12)


## The vector body font is rendered smoothed at device resolution (#214, #201).
func test_the_body_font_is_smoothed_and_covers_french() -> void:
	var font: FontFile = load(UiThemeBuilder.FONT_PATH)
	assert_not_null(font)
	assert_eq(font.antialiasing, TextServer.FONT_ANTIALIASING_GRAY)
	assert_eq(font.hinting, TextServer.HINTING_LIGHT)
	for character in FRENCH:
		assert_true(font.has_char(character.unicode_at(0)), "font lacks %s" % character)


func test_titles_use_alagard_on_its_grid() -> void:
	var theme := UiThemeBuilder.build()
	var font: FontVariation = theme.get_font("font", "TitleLabel")
	assert_eq(font.base_font.resource_path, UiThemeBuilder.TITLE_FONT_PATH)
	assert_eq(theme.get_font_size("font_size", "TitleLabel") % UiThemeBuilder.TITLE_FONT_GRID, 0)


## Two foreign monster names use the fallback for these.
const FALLBACK_NAME_CHARACTERS := "áō"


## #720: the title font itself has every character of the titles and names, without the fallback.
func test_the_title_font_has_every_character_of_the_titles() -> void:
	var font: FontFile = load(UiThemeBuilder.TITLE_FONT_PATH)
	var file := FileAccess.open("res://data/i18n/strings.csv", FileAccess.READ)
	var missing := {}
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() < 2 or not (row[0].ends_with(".title") or row[0].ends_with(".name")):
			continue
		for character: String in row[1].replace("%s", "").replace("%d", ""):
			if character.unicode_at(0) > 32 and not font.has_char(character.unicode_at(0)) \
					and not (row[0].begins_with("monster.") and character in FALLBACK_NAME_CHARACTERS):
				missing[character] = row[0]
	assert_eq(missing, {})


## Whatever Alagard lacks, the body font draws.
func test_title_font_falls_back_for_french() -> void:
	var font: Font = load(THEME_PATH).get_font("font", "TitleLabel")
	assert_eq(font.fallbacks.size(), 1)
	assert_eq((font.fallbacks[0] as FontVariation).base_font.resource_path, UiThemeBuilder.FONT_PATH)
	var server := TextServerManager.get_primary_interface()
	var line := TextLine.new()
	line.add_string(FRENCH, font, UiThemeBuilder.FONT_SIZE_TITLE)
	for glyph: Dictionary in server.shaped_text_get_glyphs(line.get_rid()):
		assert_true(glyph["font_rid"].is_valid() and glyph["index"] != 0,
				"no glyph for %s" % FRENCH[glyph["start"]])


## Ligatures stay off (a pixel font drew them wrong, #136): one glyph per
## letter (#136).
func test_the_body_font_draws_fi_and_fl_letter_by_letter() -> void:
	var font: Font = load(THEME_PATH).default_font
	var server := TextServerManager.get_primary_interface()
	for text: String in ["fi", "fl", "ff", "ffi", "confirmer", "infligés", "vérifiez"]:
		var line := TextLine.new()
		line.add_string(text, font, UiThemeBuilder.FONT_SIZE_DEFAULT)
		var glyphs := server.shaped_text_get_glyphs(line.get_rid())
		assert_eq(glyphs.size(), text.length(), text)


func test_saved_theme_matches_the_builder() -> void:
	var saved: Theme = load(THEME_PATH)
	var built := UiThemeBuilder.build()
	assert_not_null(saved, "run ui/themes/build_theme.gd")
	assert_eq(saved.default_font_size, built.default_font_size)
	assert_eq((saved.default_font as FontVariation).base_font.resource_path, UiThemeBuilder.FONT_PATH)
	for type in ["Button", "PrimaryButton", "Label", "SmallLabel", "TitleLabel", "PanelContainer", "HpBar", "EnergyBar"]:
		for data_type in Theme.DATA_TYPE_MAX:
			var saved_items := Array(saved.get_theme_item_list(data_type, type))
			var built_items := Array(built.get_theme_item_list(data_type, type))
			saved_items.sort()
			built_items.sort()
			assert_eq(saved_items, built_items, "%s items differ, regenerate main_theme.tres" % type)
	var saved_button: StyleBoxTexture = saved.get_stylebox("normal", "PrimaryButton")
	var built_button: StyleBoxTexture = built.get_stylebox("normal", "PrimaryButton")
	assert_eq(saved_button.texture.resource_path, built_button.texture.resource_path)


## E10-32: no default scrollbar or dropdown left.
func test_scrollbars_are_thin_and_have_no_track() -> void:
	var saved: Theme = load(THEME_PATH)
	for type: String in ["VScrollBar", "HScrollBar"]:
		assert_true(saved.get_stylebox("scroll", type) is StyleBoxEmpty, type)
		var grabber := saved.get_stylebox("grabber", type) as StyleBoxFlat
		assert_eq(grabber.bg_color, UiPalette.FRAME, type)
		assert_eq(grabber.get_minimum_size(), Vector2.ONE * UiThemeBuilder.SCROLL_WIDTH, type)
		assert_gt(grabber.corner_radius_top_left, 0, type)


func test_dropdowns_are_chunky_with_tall_marked_rows() -> void:
	var saved: Theme = load(THEME_PATH)
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		assert_true(saved.has_stylebox(state, "OptionButton"), state)
	var panel := saved.get_stylebox("panel", "PopupMenu") as StyleBoxTexture
	assert_string_ends_with(panel.texture.resource_path, "panel.png")
	var line := saved.default_font.get_height(saved.default_font_size)
	assert_gte(line + saved.get_constant("v_separation", "PopupMenu"),
			float(UiThemeBuilder.MENU_ROW))
	assert_eq(saved.get_icon("radio_checked", "PopupMenu"), UiIcons.texture("menu_mark_on"))


func test_textures_use_nearest_filter_by_default() -> void:
	assert_eq(
		ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter"),
		0, "project default texture filter must be Nearest")


## Counters and stats keep their place: every digit is as wide as the others.
func test_the_digits_are_tabular() -> void:
	var font: Font = load(THEME_PATH).default_font
	var size := UiThemeBuilder.FONT_SIZE_DEFAULT
	var width := font.get_string_size("00000000", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	for digit in "123456789":
		assert_almost_eq(font.get_string_size(digit.repeat(8), HORIZONTAL_ALIGNMENT_LEFT, -1,
				size).x, width, 0.5, digit)
