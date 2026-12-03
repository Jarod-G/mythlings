extends GutTest
## E10-40: one backdrop style per element, neutral for the rest.


func test_every_element_has_its_own_style_from_the_palette() -> void:
	var seen := {}
	for element: String in MonsterDef.ELEMENTS:
		assert_true(ElementBackdrop.has_style(element), element)
		assert_eq(ElementBackdrop.tint(element), UiPalette.ELEMENTS[element], element)
		seen[ElementBackdrop.tint(element)] = true
	assert_eq(seen.size(), MonsterDef.ELEMENTS.size(), "one color each")


func test_an_unknown_element_stays_neutral() -> void:
	for element in ["", "void", "unknown"]:
		assert_false(ElementBackdrop.has_style(element), element)
		assert_eq(ElementBackdrop.tint(element), UiPalette.MUTED)


func test_the_tint_stays_soft_under_the_text() -> void:
	assert_lte(ElementBackdrop.TINT_ALPHA, 0.25)
	for element: String in MonsterDef.ELEMENTS:
		var shown := UiPalette.PANEL.blend(Color(ElementBackdrop.tint(element), ElementBackdrop.TINT_ALPHA))
		assert_gte(LongPressButton.contrast(UiPalette.TEXT, shown), 4.5, element)


func test_each_style_draws_without_error() -> void:
	for element: String in MonsterDef.ELEMENTS:
		var holder := Control.new()
		holder.size = Vector2(96, 96)
		add_child_autofree(holder)
		var backdrop := ElementBackdrop.new()
		holder.add_child(backdrop)
		backdrop.element_id = element
		await wait_process_frames(1)
		assert_eq(backdrop.element_id, element)
