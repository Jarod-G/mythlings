extends GutTest
## E11-4: one line of chips, one chosen at a time.


func _chips() -> FilterChips:
	var chips := FilterChips.new()
	chips.size = Vector2(200, 48)
	add_child_autofree(chips)
	for id: String in ["", "flame", "tide", "frost", "storm"]:
		chips.add_chip(id, "Tous" if id == "" else id)
	return chips


func test_the_first_chip_starts_chosen_and_a_tap_chooses_another() -> void:
	var chips := _chips()
	watch_signals(chips)
	assert_eq(chips.get_selected(), "")
	chips.get_chip("tide").pressed.emit()
	assert_eq(chips.get_selected(), "tide")
	assert_signal_emitted_with_parameters(chips, "chosen", ["tide"])
	assert_eq(chips.get_chip("tide").theme_type_variation, &"SelectedButton")
	assert_eq(chips.get_chip("").theme_type_variation, &"")


func test_select_is_silent_and_ignores_the_unknown() -> void:
	var chips := _chips()
	watch_signals(chips)
	chips.select("frost")
	chips.select("nothing")
	assert_eq(chips.get_selected(), "frost")
	assert_signal_not_emitted(chips, "chosen")


func test_chips_are_touch_targets_and_the_line_scrolls() -> void:
	var chips := _chips()
	await wait_process_frames(2)
	for id: String in chips.get_ids():
		assert_gte(chips.get_chip(id).size.x, 48.0, id)
		assert_gte(chips.get_chip(id).size.y, 48.0, id)
	assert_true(chips.has_more(1), "the rest is a drag away")
