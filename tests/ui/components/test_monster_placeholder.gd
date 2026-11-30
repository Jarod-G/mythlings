extends GutTest
## E2-3: element placeholders (icon + shape + color) and HP / energy bars.

const PLACEHOLDER_SCENE := "res://ui/components/monster_placeholder.tscn"


func test_every_element_has_a_16px_icon() -> void:
	for element_id in UiPalette.ELEMENTS:
		var icon: Texture2D = load(ElementBadge.ICON_PATH % element_id)
		assert_not_null(icon, "missing icon for %s" % element_id)
		if icon:
			assert_eq(icon.get_size(), Vector2(16, 16), element_id)


func test_every_element_has_its_own_icon_at_every_size() -> void:
	for size: int in ElementBadge.SIZES:
		var symbols := {}
		for element_id: String in UiPalette.ELEMENTS:
			var icon := ElementBadge.icon(element_id, size)
			assert_not_null(icon, "%s %d" % [element_id, size])
			assert_eq(icon.get_size(), Vector2(size, size), element_id)
			# The silhouette of the symbol: shapes differ, not only colors.
			var image := icon.get_image()
			var badge := image.get_pixel(size / 2, 1)
			var mask := ""
			for y in range(size / 8, size - size / 8):
				for x in range(size / 8, size - size / 8):
					mask += "0" if image.get_pixel(x, y).is_equal_approx(badge) else "1"
			symbols[mask] = true
		assert_eq(symbols.size(), UiPalette.ELEMENTS.size(), "%d: two icons look alike" % size)


func test_a_badge_scales_its_icon_by_whole_steps() -> void:
	for entry: Array in [[8, 16, 1], [16, 16, 1], [24, 24, 1], [32, 32, 1], [48, 24, 2],
			[96, 32, 3], [112, 32, 3]]:
		assert_eq(ElementBadge.fit(entry[0]), Vector2i(entry[1], entry[2]), str(entry[0]))


func test_icons_use_no_other_element_color() -> void:
	for element_id in UiPalette.ELEMENTS:
		var image: Image = ElementBadge.icon(element_id, 32).get_image()
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x, y)
				if pixel.a == 0.0:
					continue
				var html := pixel.to_html(false)
				assert_has(UiPalette.SOURCE, html, "%s icon color %s not in palette" % [element_id, html])
				for other_id in UiPalette.ELEMENTS:
					if other_id != element_id and UiPalette.element(other_id).to_html(false) == html:
						fail_test("%s icon uses the %s color" % [element_id, other_id])


func test_bars_show_the_ratio_as_0_to_100() -> void:
	assert_almost_eq(MonsterPlaceholder.ratio_percent(50, 200), 25.0, 0.001)
	assert_almost_eq(MonsterPlaceholder.ratio_percent(300, 300), 100.0, 0.001)
	assert_almost_eq(MonsterPlaceholder.ratio_percent(0, 300), 0.0, 0.001)


func test_bars_clamp_and_survive_a_zero_max() -> void:
	assert_eq(MonsterPlaceholder.ratio_percent(-5, 100), 0.0)
	assert_eq(MonsterPlaceholder.ratio_percent(150, 100), 100.0)
	assert_eq(MonsterPlaceholder.ratio_percent(10, 0), 0.0)


func test_placeholder_scene_wires_badge_and_bars() -> void:
	var placeholder: MonsterPlaceholder = load(PLACEHOLDER_SCENE).instantiate()
	placeholder.element_id = "frost"
	add_child_autofree(placeholder)
	placeholder.set_hp(60, 240)
	placeholder.set_energy(100, 100)
	assert_eq(placeholder.get_node("Body/Badge").element_id, "frost")
	assert_almost_eq(placeholder.get_hp_percent(), 25.0, 0.001)
	assert_almost_eq(placeholder.get_energy_percent(), 100.0, 0.001)
	placeholder.element_id = "mist"
	assert_eq(placeholder.get_node("Body/Badge").element_id, "mist")


func test_unknown_element_does_not_crash() -> void:
	var badge := ElementBadge.new()
	badge.element_id = "unknown"
	add_child_autofree(badge)
	await wait_process_frames(1)
	assert_true(is_instance_valid(badge))
