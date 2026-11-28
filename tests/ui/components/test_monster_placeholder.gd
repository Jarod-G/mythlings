extends GutTest
## E2-3: element placeholders (icon + shape + color) and HP / energy bars.

const PLACEHOLDER_SCENE := "res://ui/components/monster_placeholder.tscn"


func test_every_element_has_a_16px_icon() -> void:
	for element_id in UiPalette.ELEMENTS:
		var icon: Texture2D = load(ElementBadge.ICON_PATH % element_id)
		assert_not_null(icon, "missing icon for %s" % element_id)
		if icon:
			assert_eq(icon.get_size(), Vector2(16, 16), element_id)


func test_every_element_has_its_own_shape() -> void:
	var shapes := {}
	for element_id in UiPalette.ELEMENTS:
		assert_true(ElementBadge.SHAPES.has(element_id), "no shape for %s" % element_id)
		shapes[ElementBadge.SHAPES.get(element_id)] = true
	assert_eq(shapes.size(), UiPalette.ELEMENTS.size(), "two elements share a frame shape")


func test_shapes_fit_in_their_rect() -> void:
	var rect := Rect2(2, 2, 44, 44)
	for shape in ElementBadge.SHAPES.values():
		var points := ElementBadge.shape_points(shape, rect)
		assert_gte(points.size(), 3, shape)
		for p in points:
			assert_true(rect.grow(0.01).has_point(p), "%s point %s outside" % [shape, p])
		assert_true(rect.has_point(ElementBadge.icon_center(shape, rect)), shape)


func test_icons_use_no_other_element_color() -> void:
	for element_id in UiPalette.ELEMENTS:
		var image: Image = load(ElementBadge.ICON_PATH % element_id).get_image()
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
