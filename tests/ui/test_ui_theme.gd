extends GutTest
## Style guide (E8-1): palette, font and generated theme.

const THEME_PATH := "res://ui/themes/main_theme.tres"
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
		assert_has(UiPalette.SOURCE, color.to_html(false), "%s is not in Endesga 32" % color.to_html(false))


func test_element_colors_are_used_for_nothing_else() -> void:
	for ui_color in UiPalette.UI.values():
		for element_color in UiPalette.ELEMENTS.values():
			assert_ne(ui_color, element_color, "UI color %s is an element color" % ui_color.to_html(false))


func test_unknown_element_is_visible_and_not_a_palette_color() -> void:
	assert_does_not_have(UiPalette.SOURCE, UiPalette.element("unknown").to_html(false))


func test_font_sizes_never_below_12() -> void:
	assert_gte(UiThemeBuilder.FONT_SIZE_SMALL, 12)
	assert_gte(UiThemeBuilder.FONT_SIZE_DEFAULT, 12)


func test_pixel_font_is_crisp_and_covers_french() -> void:
	var font: FontFile = load(UiThemeBuilder.FONT_PATH)
	assert_not_null(font)
	assert_eq(font.antialiasing, TextServer.FONT_ANTIALIASING_NONE)
	for character in "éèêëàâîïôùûüçœÉÈÀÇŒ«»’":
		assert_true(font.has_char(character.unicode_at(0)), "font lacks %s" % character)


## The font's ligature glyphs render wrong ("confirmer" showed a stray letter): one glyph per
## letter (#136).
func test_pixel_font_draws_fi_and_fl_letter_by_letter() -> void:
	var font: FontFile = load(UiThemeBuilder.FONT_PATH)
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
	assert_eq(saved.default_font.resource_path, UiThemeBuilder.FONT_PATH)
	for type in ["Button", "PrimaryButton", "Label", "SmallLabel", "TitleLabel", "PanelContainer", "HpBar", "EnergyBar"]:
		for data_type in Theme.DATA_TYPE_MAX:
			var saved_items := Array(saved.get_theme_item_list(data_type, type))
			var built_items := Array(built.get_theme_item_list(data_type, type))
			saved_items.sort()
			built_items.sort()
			assert_eq(saved_items, built_items, "%s items differ, regenerate main_theme.tres" % type)
	var saved_button: StyleBoxTexture = saved.get_stylebox("normal", "PrimaryButton")
	var built_button: StyleBoxTexture = built.get_stylebox("normal", "PrimaryButton")
	assert_eq(saved_button.modulate_color, built_button.modulate_color)


func test_textures_use_nearest_filter_by_default() -> void:
	assert_eq(
		ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter"),
		0, "project default texture filter must be Nearest")
