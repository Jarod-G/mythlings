extends GutTest
## E2-2, E10-64: placement screen: two bands, drag & drop, tap panel, "+" sheet, Auto, confirm, touch
## target sizes.

const SCENE := "res://scenes/placement/placement_screen.tscn"
const MIN_TARGET := 48.0
const MIN_GAP := 8.0
const IDS := ["ember_fox", "granite_ram", "lantern_wisp", "tide_sprite", "storm_hare"]

var _screen: PlacementScreen


func before_each() -> void:
	_screen = load(SCENE).instantiate()
	add_child_autofree(_screen)
	var roster: Array[Dictionary] = []
	for id in IDS:
		roster.append({"monster_id": id, "level": 1})
	_screen.setup(roster, {"ember_fox": "flame", "granite_ram": "rock"})


## Puts roster monster `index` on a cell the way a drag does.
func _put(index: int, row: int, col: int) -> void:
	_screen.drop(_screen.get_cell(row, col), index)


func test_front_and_back_rows_are_on_two_bands() -> void:
	var front := _screen.get_cell(0, 0).get_parent().get_parent()
	var back := _screen.get_cell(1, 0).get_parent().get_parent()
	assert_ne(front, back)
	assert_is(front, PanelContainer)
	assert_is(back, PanelContainer)
	for col in 3:
		assert_eq(_screen.get_cell(0, col).get_parent().get_parent(), front)
		assert_eq(_screen.get_cell(1, col).get_parent().get_parent(), back)


func test_there_is_no_bench_and_no_undo() -> void:
	assert_null(_screen.find_child("BenchRow", true, false))
	assert_null(_screen.find_child("UndoButton", true, false))
	assert_eq(_screen.get_back_button().tooltip_text, "Retour")
	assert_eq(_screen.get_auto_button().text, "Auto")


func test_an_empty_cell_shows_a_plus_and_opens_the_sheet_of_free_monsters() -> void:
	assert_eq(_screen.get_cell(0, 0).text, "+")
	_put(0, 0, 1)
	assert_eq(_screen.get_cell(0, 1).text, "", "a filled cell has no plus")
	_screen.tap(_screen.get_cell(1, 2))
	assert_true(_screen.is_picking())
	assert_eq(_screen.get_picker_choices(), [1, 2, 3, 4] as Array[int], "monster 0 is placed already")
	_screen.pick(3)
	assert_false(_screen.is_picking())
	assert_eq(_screen.board.monster_at(1, 2), 3)
	assert_eq(_screen.get_cell(1, 2).get_badge().position, (_screen.get_cell(1, 2).size
			- _screen.get_cell(1, 2).get_badge().size) / 2.0, "centered")


func test_a_tap_on_a_monster_opens_its_panel_and_a_second_tap_closes_it() -> void:
	_put(2, 0, 0)
	assert_false(_screen.get_order_panel().visible)
	_screen.tap(_screen.get_cell(0, 0))
	assert_eq(_screen.get_selected(), 2)
	assert_true(_screen.get_order_panel().visible)
	assert_true(_screen.get_remove_button().visible)
	_screen.tap(_screen.get_cell(0, 0))
	assert_eq(_screen.get_selected(), -1)
	assert_false(_screen.get_order_panel().visible)


func test_tapping_an_empty_cell_with_a_panel_open_moves_the_monster_there() -> void:
	_put(0, 0, 0)
	_screen.tap(_screen.get_cell(0, 0))
	_screen.tap(_screen.get_cell(1, 1))
	assert_eq(_screen.board.monster_at(1, 1), 0)
	assert_eq(_screen.board.monster_at(0, 0), -1)
	assert_false(_screen.is_picking())


func test_retirer_takes_the_monster_off_the_grid() -> void:
	_put(1, 0, 2)
	_screen.tap(_screen.get_cell(0, 2))
	_screen.get_remove_button().pressed.emit()
	assert_false(_screen.board.is_placed(1))
	assert_eq(_screen.get_selected(), -1)


func test_drop_snaps_the_monster_to_the_cell_and_a_filled_cell_swaps() -> void:
	var cell := _screen.get_cell(0, 1)
	var data := {"placement_index": 3}
	assert_true(cell._can_drop_data(Vector2(5, 70), data))
	cell._drop_data(Vector2(5, 70), data)
	assert_eq(_screen.board.monster_at(0, 1), 3)
	_put(0, 0, 0)
	_screen.drop(_screen.get_cell(0, 1), 0)
	assert_eq(_screen.board.monster_at(0, 1), 0)
	assert_eq(_screen.board.monster_at(0, 0), 3, "swapped")


func test_the_cells_glow_while_a_monster_is_dragged() -> void:
	_screen._notification(Node.NOTIFICATION_DRAG_BEGIN)
	for col in 3:
		assert_eq(_screen.get_cell(0, col).self_modulate, PlacementScreen.GLOW)
	_screen._notification(Node.NOTIFICATION_DRAG_END)
	assert_eq(_screen.get_cell(0, 0).self_modulate, Color.WHITE)


func test_empty_slot_starts_no_drag() -> void:
	assert_null(_screen.get_cell(0, 0).drag_data())


func test_drag_preview_is_above_the_finger() -> void:
	var preview := PlacementSlot.make_drag_preview("flame")
	var badge: Control = preview.get_child(0)
	assert_lt(badge.position.y + badge.size.y, 0.0, "the whole badge is above the touch point")
	assert_almost_eq(badge.position.x + badge.size.x / 2.0, 0.0, 0.01, "centered on the finger")
	preview.free()


func test_auto_arranges_by_role_fills_and_keeps_the_orders() -> void:
	_put(0, 0, 0)
	_screen.board.set_order(0, "target", "weakest")
	_screen.auto()
	assert_true(_screen.board.is_complete(), "the empty cells were filled")
	assert_eq(_screen.board.order_of(0, "target"), "weakest", "orders are never touched")
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	for index in 5:
		var cell := _screen.board.cell_of(index)
		var role := catalog.get_def(IDS[index]).role
		if role in ["guardian", "blade"]:
			assert_eq(cell.x, 0, "%s in front" % IDS[index])
		elif role in ["arcanist", "stalker"]:
			assert_eq(cell.x, 1, "%s behind" % IDS[index])


func test_confirm_hands_the_team_over_once_complete() -> void:
	watch_signals(_screen)
	assert_true(_screen.get_confirm_button().disabled)
	var cells := [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 1), Vector2i(1, 2)]
	for i in cells.size():
		_put(i, cells[i].x, cells[i].y)
	assert_false(_screen.get_confirm_button().disabled)
	_screen.get_confirm_button().pressed.emit()
	assert_signal_emitted(_screen, "team_confirmed")
	var team: Array = get_signal_parameters(_screen, "team_confirmed")[0]
	assert_eq(team.size(), 5)
	assert_eq(team[3], {"monster_id": "tide_sprite", "level": 1, "row": 1, "col": 1})


func test_touch_targets_are_big_enough_and_spaced() -> void:
	await wait_process_frames(2)
	var targets: Array[Control] = []
	for row in 2:
		for col in 3:
			targets.append(_screen.get_cell(row, col))
	for target in targets:
		var rect := target.get_global_rect()
		assert_gte(rect.size.x, MIN_TARGET)
		assert_gte(rect.size.y, MIN_TARGET)
	targets.append(_screen.get_back_button())
	targets.append(_screen.get_auto_button())
	targets.append(_screen.get_confirm_button())
	for control in targets.slice(6):
		assert_gte(control.get_global_rect().size.y, MIN_TARGET)
	for a in targets.size():
		for b in range(a + 1, targets.size()):
			var gap := _gap(targets[a].get_global_rect(), targets[b].get_global_rect())
			assert_gte(gap, MIN_GAP, "%s / %s" % [targets[a].name, targets[b].name])


## Distance between two rects (0 when they overlap): the larger of the x and y gaps.
func _gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(b.position.x - a.end.x, a.position.x - b.end.x)
	var dy := maxf(b.position.y - a.end.y, a.position.y - b.end.y)
	return maxf(dx, dy)


## E10-64: with a full team the sixth cell is no dead end.
func test_with_five_on_the_grid_the_last_cell_has_no_plus_and_opens_no_sheet() -> void:
	var roster: Array[Dictionary] = []
	for id in IDS:
		roster.append({"monster_id": id, "level": 1})
	var extra: Array[Dictionary] = [{"monster_id": "moss_toad", "level": 1}]
	_screen.setup(roster, {}, PackedStringArray(), extra)
	var cells := [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 0), Vector2i(1, 1)]
	for i in 5:
		_put(i, cells[i].x, cells[i].y)
	assert_true(_screen.board.is_complete())
	assert_eq(_screen.get_cell(1, 2).text, "", "no plus")
	_screen.tap(_screen.get_cell(1, 2))
	assert_false(_screen.is_picking(), "nothing to pick for")
	assert_eq(_screen.get_picker_choices(), [5] as Array[int], "the free monster waits for Remplacer")


func test_remplacer_swaps_a_monster_for_a_free_one_through_the_sheet() -> void:
	var roster: Array[Dictionary] = []
	for id in IDS:
		roster.append({"monster_id": id, "level": 1})
	var extra: Array[Dictionary] = [{"monster_id": "moss_toad", "level": 1}]
	_screen.setup(roster, {}, PackedStringArray(), extra)
	var cells := [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 0), Vector2i(1, 1)]
	for i in 5:
		_put(i, cells[i].x, cells[i].y)
	_screen.tap(_screen.get_cell(0, 1))
	assert_true(_screen.get_replace_button().visible)
	_screen.get_replace_button().pressed.emit()
	assert_true(_screen.is_picking())
	_screen.pick(5)
	assert_eq(_screen.board.monster_at(0, 1), 5, "the free monster took the cell")
	assert_false(_screen.board.is_placed(1), "the other left the grid")
	assert_eq(_screen.board.placed_count(), 5)


func test_the_panel_shows_name_stats_and_orders_together() -> void:
	var roster: Array[Dictionary] = []
	for id in IDS:
		roster.append({"monster_id": id, "level": 3})
	_screen.setup(roster, {}, PackedStringArray(), [], {}, {"ember_fox": {"hp": 3000, "atk": 250, "def": 120, "spd": 105}})
	_put(0, 0, 0)
	_screen.tap(_screen.get_cell(0, 0))
	await wait_process_frames(2)
	var name_label: Label = _screen._panel_name
	assert_string_contains(name_label.text, "Renard de Braise")
	assert_string_contains(_screen.get_stats_text(), "PV 3000")
	assert_string_contains(_screen.get_stats_text(), "ATQ 250")
	var orders := _screen.get_order_panel().get_global_rect()
	var name_rect := name_label.get_global_rect()
	assert_lt(name_rect.end.y, orders.position.y + 1.0, "the name is above its orders")
	assert_lt(orders.position.y - name_rect.end.y, 70.0, "and close to them")



## E10-64 part 2: the stage.
func test_the_ground_is_the_place_of_the_fight() -> void:
	_screen.set_place("amber_dunes")
	assert_eq(_screen.get_backdrop().get_place(), "amber_dunes")
	assert_true(_screen.get_backdrop().get_index() < _screen.get_node("Margin").get_index(), "behind the cells")


func test_a_monster_shows_its_level_and_stands_larger() -> void:
	_screen.setup([{"monster_id": "ember_fox", "level": 12}, {"monster_id": "granite_ram", "level": 3}] as Array[Dictionary],
			{"ember_fox": "flame"})
	_put(0, 0, 0)
	var cell := _screen.get_cell(0, 0)
	assert_eq(cell.get_level_text(), "Niv. 12")
	assert_eq(_screen.get_cell(0, 1).get_level_text(), "", "an empty cell has none")
	assert_gte(cell.get_portrait().size.x, 64.0)


func test_power_and_active_lineages_show_at_the_top() -> void:
	assert_eq(_screen.get_chip_texts().size(), 0, "nothing on the grid")
	var roster: Array[Dictionary] = []
	for id in ["ember_fox", "granite_ram"]:
		roster.append({"monster_id": id, "level": 1})
	_screen.setup(roster, {}, PackedStringArray(), [] as Array[Dictionary], {"ember_fox": 120, "granite_ram": 80})
	_put(0, 0, 0)
	_put(1, 1, 0)
	assert_eq(_screen.get_power_text(), "200")


func test_the_hovered_cell_shows_a_ghost_and_only_one_at_a_time() -> void:
	var data := {"placement_index": 0, "monster_id": "ember_fox", "element": "flame"}
	var first := _screen.get_cell(0, 0)
	var second := _screen.get_cell(0, 1)
	assert_true(first._can_drop_data(Vector2.ZERO, data))
	assert_true(first.has_ghost())
	assert_true(second._can_drop_data(Vector2.ZERO, data))
	assert_true(second.has_ghost())
	assert_false(first.has_ghost(), "the ghost follows the finger")
	second._drop_data(Vector2.ZERO, data)
	assert_false(second.has_ghost())
	first._can_drop_data(Vector2.ZERO, data)
	first._notification(Node.NOTIFICATION_DRAG_END)
	assert_false(first.has_ghost())


func test_the_larger_cells_fit_the_screen_in_both_heights() -> void:
	for height in [640.0, 600.0]:
		var frame := Control.new()
		frame.size = Vector2(360, height)
		add_child_autofree(frame)
		var screen: PlacementScreen = load(SCENE).instantiate()
		frame.add_child(screen)
		await wait_process_frames(2)
		var area := Rect2(Vector2.ZERO, frame.size)
		for row in 2:
			for col in 3:
				assert_true(area.encloses(screen.get_cell(row, col).get_global_rect()), "%s %d,%d" % [height, row, col])
		assert_lte(screen.get_cell(1, 0).get_global_rect().end.y,
				screen.get_confirm_button().get_global_rect().position.y, "above the buttons %s" % height)


func test_the_sheet_shows_sprite_name_and_level_by_element_tired_greyed() -> void:
	var roster: Array[Dictionary] = []
	for entry: Array in [["ember_fox", 3], ["tide_sprite", 12], ["granite_ram", 7], ["moss_toad", 12]]:
		roster.append({"monster_id": entry[0], "level": entry[1]})
	_screen.setup(roster, FightScreen.load_elements(), PackedStringArray(["granite_ram"]))
	for i in roster.size():
		_screen.board.remove(i)
	_screen.open_picker(0, 0)
	await wait_process_frames(2)
	var rows := _screen.get_picker_rows()
	assert_eq(rows.map(func(row: Button) -> int: return row.get_meta(&"index")), [0, 1, 3, 2],
			"element order")
	assert_eq((rows[0].find_child("Level", true, false) as Label).text, "Niv. 3")
	assert_eq((rows[3].find_child("Level", true, false) as Label).text, "Niv. 7 · Épuisé")
	assert_true(rows[3].disabled, "a tired monster cannot be tapped")
	for row in rows:
		var portrait: MonsterPortrait = row.find_children("*", "MonsterPortrait", true, false)[0]
		assert_true(portrait.has_sprite())
		assert_gte(row.size.y, 48.0)


func test_the_sheet_filters_and_groups_by_element() -> void:
	var roster: Array[Dictionary] = [{"monster_id": "granite_ram", "level": 9},
			{"monster_id": "ember_fox", "level": 2}, {"monster_id": "tide_sprite", "level": 4},
			{"monster_id": "kitsune_b", "level": 7}]
	_screen.setup(roster, {"ember_fox": "flame", "kitsune_b": "flame", "granite_ram": "rock",
			"tide_sprite": "tide"})
	_screen.open_picker(0, 0)
	var order := func() -> Array:
		return _screen.get_picker_rows().map(func(row: Button) -> int: return row.get_meta(&"index"))
	assert_eq(order.call(), [3, 1, 2, 0], "element order, then level")
	var chips := _screen.get_picker_filter()
	assert_eq(chips.get_ids(), ["", "flame", "tide", "rock"])
	chips.get_chip("flame").pressed.emit()
	assert_eq(order.call(), [3, 1])
	_screen.pick(3)
	_screen.open_picker(0, 1)
	assert_eq(order.call(), [1], "the filter is kept")
	_screen.hide()
	assert_eq(chips.get_selected(), "")


func test_the_element_chips_are_round_icons_without_words() -> void:
	_screen.setup([{"monster_id": "ember_fox"}] as Array[Dictionary], {"ember_fox": "flame"})
	_screen.open_picker(0, 0)
	await wait_process_frames(2)
	var chips := _screen.get_picker_filter()
	for id: String in chips.get_ids():
		var chip := chips.get_chip(id)
		assert_eq(chip.text, "", id)
		assert_not_null(chip.icon, id)
		assert_ne(chip.tooltip_text, "", id)
		assert_eq(chip.size, FilterChips.ROUND_SIZE, id)
	assert_eq(chips.get_chip("").modulate, Color.WHITE)
	assert_eq(chips.get_chip("flame").modulate, FilterChips.DIMMED)
	chips.get_chip("flame").pressed.emit()
	assert_eq(chips.get_chip("flame").modulate, Color.WHITE)
## #631: the sprite stands on its ground line, so the level has its own row under it.
func test_the_level_the_element_and_the_feet_of_a_cell_do_not_overlap() -> void:
	for height: float in [640.0, 800.0]:
		_screen.set_deferred(&"size", Vector2(360, height))
		_put(0, 0, 0)
		await wait_process_frames(2)
		var cell := _screen.get_cell(0, 0)
		var portrait := cell.get_portrait()
		var feet := portrait.position.y + PlacementSlot.FEET
		assert_lte(feet, cell.size.y - PlacementSlot.LEVEL_ROW + 0.5, "%s" % height)
		var icon := cell.get_element_icon()
		assert_gte(icon.get_global_rect().position.y,
				cell.global_position.y + cell.size.y - PlacementSlot.LEVEL_ROW - 1.0, "beside the level %s" % height)


## #874: the enemies of the fight to come stand opposite, and a tap shows their skills.
func test_the_enemies_stand_above_the_grid_and_a_tap_shows_their_skills() -> void:
	_screen.set_enemies([{"monster_id": "ember_fox", "row": 0, "col": 0, "level": 7},
			{"monster_id": "hollow_slime", "row": 1, "col": 2, "level": 7}])
	await wait_process_frames(3)
	var foes := _screen.get_enemy_slots()
	assert_eq(foes.size(), 2)
	assert_eq(foes[0].get_level_text(), "Niv. 7")
	assert_null(foes[0].drag_data(), "an enemy is not dragged")
	var grid := _screen.get_cell(0, 0).get_global_rect()
	for foe in foes:
		assert_lte(foe.get_global_rect().end.y, grid.position.y)
		assert_true(_screen.get_global_rect().encloses(foe.get_global_rect()))
	assert_gt(foes[0].global_position.y, foes[1].global_position.y, "their front row faces ours")
	foes[0].pressed.emit()
	var sheet := _screen.get_enemy_sheet()
	assert_true(sheet.visible)
	assert_string_contains(sheet.get_title_text(), "Niv. 7")
	assert_eq(sheet.get_cards().size(), 2, "passive and ultimate")
	foes[1].pressed.emit()
	assert_eq(sheet.get_cards().size(), 1, "a wild monster only hits")


func test_an_active_link_has_a_thread_and_a_card() -> void:
	var roster: Array[Dictionary] = [{"monster_id": "sun_cobra"}, {"monster_id": "bennu_phoenix"}]
	_screen.setup(roster)
	_put(0, 0, 0)
	_put(1, 0, 1)
	assert_eq(_screen.get_link_layer().get_threads().size(), 1)
	assert_false(_screen.get_link_layer().get_threads()[0]["hint"])
	var card := _screen.get_link_card()
	assert_eq(card.get_title_text(), "La cour du soleil")
	assert_eq(card.get_line_texts(), PackedStringArray(["Bouclier de 8 % au départ",
			"Duo après leurs ultimes : soigne toute l'équipe"]))


func test_a_tap_on_a_thread_names_its_duo() -> void:
	var roster: Array[Dictionary] = [{"monster_id": "sun_cobra"}, {"monster_id": "bennu_phoenix"},
			{"monster_id": "tanuki_drummer"}, {"monster_id": "kodama_sprout"}]
	_screen.setup(roster)
	_put(0, 0, 0)
	_put(1, 0, 1)
	_put(2, 1, 0)
	_put(3, 1, 1)
	await wait_process_frames(2)
	for id: String in ["solar_court", "forest_night"]:
		var tap := _screen.get_link_layer().get_tap(id)
		assert_gte(tap.size.y, 44.0)
		tap.pressed.emit()
		assert_eq(_screen.get_link_card().get_title_text(), tr("link.%s.name" % id))


func test_linked_monsters_apart_get_a_hint_that_names_nothing() -> void:
	var roster: Array[Dictionary] = [{"monster_id": "sun_cobra"}, {"monster_id": "bennu_phoenix"}]
	_screen.setup(roster)
	_put(0, 0, 0)
	assert_eq(_screen.get_link_card().get_title_text(), "", "the other is not in the team")
	_put(1, 0, 2)
	assert_true(_screen.get_link_layer().get_threads()[0]["hint"])
	var card := _screen.get_link_card()
	assert_eq(card.get_title_text(), "Ces deux-là se cherchent…")
	var text := " ".join(card.get_line_texts())
	assert_false("soleil" in text or "%" in text, text)


func test_two_enemy_rows_and_a_link_fit_a_short_phone() -> void:
	_screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_screen.size = Vector2(360, 640)
	var roster: Array[Dictionary] = [{"monster_id": "sun_cobra"}, {"monster_id": "bennu_phoenix"}]
	_screen.setup(roster)
	_screen.set_team_title("Équipe")
	_screen.set_enemies([{"monster_id": "ember_fox", "row": 0, "col": 0, "level": 1},
			{"monster_id": "ember_fox", "row": 1, "col": 0, "level": 1}])
	_put(0, 0, 0)
	_put(1, 0, 1)
	await wait_physics_frames(2)
	assert_lte(_screen.get_node("Margin").get_combined_minimum_size().y, 640.0)


func test_avant_hides_under_the_front_middle_monster() -> void:
	var label: Label = _screen.get_node("%FrontLabel")
	assert_eq(label.self_modulate.a, 1.0)
	_put(0, 0, 1)
	assert_eq(label.self_modulate.a, 0.0)
