extends GutTest
## E10-61: a tap on a currency or XP icon opens its glossary entry; a drag does not.


func after_each() -> void:
	InfoTooltip.close_open()


func _click(control: Control, pressed: bool, at := Vector2(5, 5)) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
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
	_click(label, true)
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


## A drag that starts on an icon scrolls the list under it and never opens the tooltip, at any speed.
func _drag_over(kind: String, step: float) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(360, 640)
	add_child_autofree(viewport)
	var root := Control.new()
	root.size = Vector2(360, 640)
	viewport.add_child(root)
	var scroll := ScrollContainer.new()
	scroll.size = Vector2(360, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var icon: Control
	if kind == "chip":
		var chip := CurrencyChip.new()
		chip.show_amount("gold", 5)
		icon = chip
	else:
		var label := CostLabel.new()
		label.show_cost("{gold} 5")
		icon = label
	box.add_child(icon)
	for i in 20:
		var filler := Control.new()
		filler.custom_minimum_size = Vector2(0, 96)
		box.add_child(filler)
	await wait_process_frames(3)
	var from := icon.get_global_rect().position + Vector2(10, 8)
	var emulate := Input.emulate_touch_from_mouse
	Input.emulate_touch_from_mouse = true
	_push(viewport, true, from, Vector2.ZERO)
	await wait_process_frames(1)
	var at := from
	for i in int(160.0 / step):
		at += Vector2(0, -step)
		_push(viewport, null, at, Vector2(0, -step))
		await wait_process_frames(1)
	_push(viewport, false, at, Vector2.ZERO)
	await wait_process_frames(2)
	Input.emulate_touch_from_mouse = emulate
	assert_gt(scroll.scroll_vertical, 0, "%s at %d px: the list scrolled" % [kind, step])
	assert_false(InfoTooltip.is_open(), "%s at %d px: a drag opens nothing" % [kind, step])


func _push(viewport: SubViewport, pressed: Variant, at: Vector2, relative: Vector2) -> void:
	if pressed == null:
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		motion.relative = relative
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		viewport.push_input(motion)
		return
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = pressed
	click.position = at
	click.global_position = at
	viewport.push_input(click)


func test_a_drag_on_a_chip_scrolls_and_opens_nothing() -> void:
	for step in [4.0, 12.0, 20.0]:
		await _drag_over("chip", step)


func test_a_drag_on_a_cost_label_scrolls_and_opens_nothing() -> void:
	for step in [4.0, 12.0, 20.0]:
		await _drag_over("label", step)
