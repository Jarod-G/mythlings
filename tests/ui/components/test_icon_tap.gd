extends GutTest
## E10-61: a tap on a currency or XP icon opens its glossary entry; a drag does not.


func after_each() -> void:
	InfoTooltip.close_open()


func _click(control: Control, pressed: bool, at := Vector2(5, 5)) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	control.gui_input.emit(event)


func test_terms_of_icons() -> void:
	assert_eq(IconTap.term_of("gold"), "gold")
	assert_eq(IconTap.term_of("xp"), "xp_storyteller")
	assert_eq(IconTap.term_of("flame"), "flame")
	assert_eq(IconTap.term_of("nothing"), "")
	for term in ["xp_storyteller"]:
		assert_ne(tr(Glossary.title_key(term)), Glossary.title_key(term), "translated")


func test_a_tap_on_a_chip_opens_its_entry_and_a_drag_does_not() -> void:
	var chip := CurrencyChip.new()
	add_child_autofree(chip)
	chip.show_amount("scales", 12)
	await wait_process_frames(1)
	_click(chip, true)
	_click(chip, false, Vector2(80, 5))
	assert_false(InfoTooltip.is_open(), "moved: a drag")
	_click(chip, true)
	_click(chip, false)
	assert_true(InfoTooltip.is_open())
	assert_eq(InfoTooltip._open._title.text, "Écailles")
	assert_eq(chip.mouse_filter, Control.MOUSE_FILTER_PASS)


func test_a_tap_on_an_icon_of_a_cost_label_names_that_icon() -> void:
	var label := CostLabel.new()
	add_child_autofree(label)
	label.show_cost("{xp} 40 · {gold} 5")
	label.meta_clicked.emit("xp")
	assert_true(InfoTooltip.is_open())
	assert_eq(InfoTooltip._open._title.text, "XP de Conteur")
	label.meta_clicked.emit("gold")
	assert_eq(InfoTooltip._open._title.text, "Or")
	label.meta_clicked.emit("no_such_thing")
	assert_eq(InfoTooltip._open._title.text, "Or", "an unknown icon opens nothing new")
	assert_eq(label.mouse_filter, Control.MOUSE_FILTER_PASS)
	assert_string_contains(label.text, "[url=xp]")


func test_a_reward_tile_names_its_resource() -> void:
	var list := RewardList.new()
	add_child_autofree(list)
	list.show_entries([{"kind": "storyteller", "amount": 50, "rank_up": 0, "rank": 3}])
	list.finish()
	var tile: Control = list.get_children().filter(func(n: Node) -> bool: return n is PanelContainer \
			or n.find_children("*", "PanelContainer", true, false).size() > 0)[0]
	var target: Control = tile if tile is PanelContainer and tile.mouse_filter == Control.MOUSE_FILTER_PASS \
			else tile.find_children("*", "PanelContainer", true, false).filter(
			func(c: Control) -> bool: return c.mouse_filter == Control.MOUSE_FILTER_PASS)[0]
	_click(target, true)
	_click(target, false)
	assert_eq(InfoTooltip._open._title.text, "XP de Conteur")
