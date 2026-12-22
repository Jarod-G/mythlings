extends GutTest
## E10-1: the theme variations, the kit components and the icon set.

var _frame: Control


func before_each() -> void:
	_frame = Control.new()
	_frame.size = Vector2(360, 640)
	_frame.theme = load("res://ui/themes/main_theme.tres")
	add_child_autofree(_frame)


func test_the_theme_has_every_kit_variation() -> void:
	var theme: Theme = load("res://ui/themes/main_theme.tres")
	for type: String in ["OrnatePanel", "Card", "Chip", "Badge", "PrimaryButton", "GhostButton",
			"BadgeLabel", "SectionLabel", "NavButton"]:
		assert_ne(theme.get_type_variation_base(type), &"", type)


func test_every_icon_exists_at_both_sizes_in_palette_colors() -> void:
	var needed: Array = []
	for role in MonsterDef.ROLES:
		needed.append("role_" + role)
	for stat: String in ["hp", "atk", "def", "spd"]:
		needed.append("stat_" + stat)
	for currency in PlayerState.CURRENCIES:
		needed.append("currency_" + currency)
	for id: String in needed + ["currency_essences", "currency_fragments", "lock", "mode_well"]:
		assert_has(UiIcons.IDS, id)
	for id in UiIcons.IDS:
		for size in UiIcons.SIZES:
			var texture := UiIcons.texture(id, size)
			assert_not_null(texture, "%s %d" % [id, size])
			if texture == null:
				continue
			assert_eq(texture.get_size(), Vector2(size, size), id)
			var image := texture.get_image()
			for y in size:
				for x in size:
					var color := image.get_pixel(x, y)
					if color.a > 0.0 and not color.to_html(false) in UiPalette.SOURCE:
						assert_true(false, "%s %d: %s" % [id, size, color.to_html(false)])
						return
	assert_null(UiIcons.texture("nothing"))


func test_icon_masks_are_12_by_12() -> void:
	var builder: GDScript = load("res://tools/icons/build_icons.gd")
	var icons: Dictionary = builder.get_script_constant_map()["ICONS"]
	var by_hand: Array = builder.get_script_constant_map()["HAND_ICONS"]
	assert_eq(icons.size() + by_hand.size(), UiIcons.IDS.size())
	for id: String in icons:
		assert_eq(icons[id].size(), 12, id)
		for line: String in icons[id]:
			assert_eq(line.length(), 12, "%s \"%s\"" % [id, line])


func test_a_currency_chip_shows_its_icon_and_rounded_amount() -> void:
	var chip := CurrencyChip.new()
	_frame.add_child(chip)
	chip.show_amount("gold", 12400)
	assert_eq(chip.get_amount_text(), "12.4k")
	assert_eq(chip.get_icon(), UiIcons.texture("currency_gold"))


func test_a_badge_is_a_lock_a_new_mark_or_a_count() -> void:
	var badge := Badge.new()
	_frame.add_child(badge)
	badge.show_lock()
	assert_true(badge.has_icon())
	assert_eq(badge.get_text(), "")
	badge.show_new()
	assert_eq(badge.get_text(), "Nouveau")
	assert_false(badge.has_icon())
	badge.show_count(3)
	assert_eq([badge.get_text(), badge.visible], ["3", true])
	badge.show_count(0)
	assert_false(badge.visible)


func test_a_section_header_spans_its_line() -> void:
	var header := SectionHeader.new()
	_frame.add_child(header)
	header.set_title("Reliques")
	assert_eq(header.get_title(), "Reliques")
	assert_eq(header.find_children("*", "HSeparator", false, false).size(), 2)
