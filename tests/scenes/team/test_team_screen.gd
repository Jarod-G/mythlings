extends GutTest
## E7-5, E10-4: the Team tab picks up to 5 of the owned monsters, saved through the core.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const OWNED := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare", "moss_toad"]

var _main: Control
var _screen: TeamScreen
var _state: PlayerState
var _quits := 0


func before_each() -> void:
	_quits = 0


## Opens the Team tab for a player owning `owned`, with `team` already saved.
func _open(owned: Array = OWNED, team: Array = []) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in owned.size():
		data["monsters"][owned[i]] = {"level": 1 + i, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	data["team"] = team
	_state = PlayerState.from_dict(data)
	assert_not_null(_state)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW + 50
	_main.quit_app = func() -> void: _quits += 1
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	_main.get_nav_bar().get_tab_button("team").pressed.emit()
	_screen = _main.get_team_screen()
	await wait_process_frames(3)


func _tap(id: String) -> void:
	_screen.get_row(id).pressed.emit()
	var button := _screen.get_panel().get_toggle_button()
	if not button.disabled:
		button.pressed.emit()
	else:
		_screen.toggle(id)


func _team_ids() -> Array:
	return _state.get_team().map(func(unit: Dictionary) -> String: return unit["monster_id"])


func test_lists_the_owned_monsters_highest_level_first() -> void:
	await _open()
	assert_true(_screen.visible)
	var expected := OWNED.duplicate()
	expected.reverse()
	assert_eq(_screen.get_row_ids(), expected)
	assert_eq(_screen.get_count_text(), "Équipe : 0 / 5")


func test_a_tap_adds_to_the_team_through_the_core() -> void:
	await _open()
	watch_signals(_state)
	_tap("ember_fox")
	assert_signal_emit_count(_state, "changed", 1)
	assert_eq(_state.get_team(), [{"monster_id": "ember_fox", "row": 0, "col": 0}])
	assert_eq(_state.get_updated_at(), NOW + 50)
	assert_eq(_screen.get_status_text("ember_fox"), "En équipe")
	assert_true(_screen.get_row("ember_fox").button_pressed)
	assert_eq(_screen.get_count_text(), "Équipe : 1 / 5")


func test_the_others_are_marked_as_benched() -> void:
	await _open()
	_tap("ember_fox")
	for id: String in OWNED.slice(1):
		assert_eq(_screen.get_status_text(id), "Au banc", id)
		assert_false(_screen.get_row(id).button_pressed, id)
	assert_eq(_screen.get_hint_text(), "", "nothing to explain")


func test_a_second_tap_sends_back_to_the_bench() -> void:
	await _open()
	_tap("ember_fox")
	_tap("ember_fox")
	assert_eq(_state.get_team(), [])
	assert_eq(_screen.get_status_text("ember_fox"), "Au banc")


func test_a_sixth_monster_is_refused_with_a_reason() -> void:
	await _open()
	for id: String in OWNED.slice(0, 5):
		_tap(id)
	watch_signals(_state)
	_tap("moss_toad")
	assert_signal_not_emitted(_state, "changed")
	assert_eq(_team_ids(), OWNED.slice(0, 5))
	assert_false(_screen.get_row("moss_toad").button_pressed)
	assert_eq(_screen.get_hint_text(), "Équipe complète : retirez d'abord un monstre.")
	assert_eq(PlayerState.validate(_state.to_dict()), PackedStringArray())


func test_units_that_stay_keep_their_cell_and_orders() -> void:
	var team := [{"monster_id": "ember_fox", "row": 1, "col": 2, "orders": {"target": "weakest"}},
			{"monster_id": "tide_sprite", "row": 0, "col": 1}]
	await _open(OWNED, team)
	_tap("granite_ram")
	_tap("tide_sprite")
	assert_eq(_state.get_team(), [team[0], {"monster_id": "granite_ram", "row": 0, "col": 0}])


func test_a_newcomer_takes_the_first_free_cell() -> void:
	var team := [{"monster_id": "ember_fox", "row": 0, "col": 0}]
	assert_eq(TeamPicks.toggled(team, "tide_sprite")[1], {"monster_id": "tide_sprite", "row": 0, "col": 1})
	assert_eq(team.size(), 1, "the input is not changed")


func test_the_screen_shows_the_saved_team_when_reopened() -> void:
	await _open()
	_tap("storm_hare")
	_main.show_home()
	assert_false(_screen.visible)
	_main.get_nav_bar().get_tab_button("team").pressed.emit()
	assert_eq(_screen.get_status_text("storm_hare"), "En équipe")


func test_a_new_player_is_told_there_is_nothing_yet() -> void:
	await _open([])
	assert_eq(_screen.get_row_ids(), [])
	assert_eq(_screen.get_hint_text(), "Aucun monstre capturé pour le moment.")
	assert_true(_screen.get_empty_state().get_button().is_visible_in_tree())
	_screen.get_empty_state().get_button().pressed.emit()
	assert_false(_screen.visible, "off to catch one")


## E11-4: one tap per sort, round and round, on the same line as the filters.
func test_the_sort_button_cycles_and_names_the_sort() -> void:
	await _open()
	var button := _screen.get_sort_button()
	assert_eq(button.text, "Tri : Niveau")
	for expected: String in ["Puissance", "Élément", "Rôle", "Niveau"]:
		button.pressed.emit()
		assert_eq(button.text, "Tri : %s" % expected)
	assert_eq(button.get_global_rect().position.y,
			_screen.get_filter_chips().get_global_rect().position.y)


func test_targets_are_big_apart_and_above_the_navigation_bar() -> void:
	await _open()
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	var targets: Array[Control] = [_screen.get_sort_button(),
			_screen.get_filter_chips().get_chip("")]
	for row in PlayerState.GRID_ROWS:
		for col in PlayerState.GRID_COLS:
			targets.append(_screen.get_cell(Vector2i(row, col)))
	for id: String in _screen.get_row_ids():
		targets.append(_screen.get_row(id))
	for i in targets.size():
		var rect := targets[i].get_global_rect()
		assert_gte(rect.size.y, 48.0, "target %d" % i)
		assert_gte(rect.size.x, 48.0, "target %d" % i)
		assert_gte(rect.position.x, screen.position.x, "target %d" % i)
		assert_lte(rect.end.x, screen.end.x, "target %d" % i)
		for j in range(i + 1, targets.size()):
			assert_false(rect.grow(7.9).intersects(targets[j].get_global_rect()),
					"targets %d and %d" % [i, j])
	var nav: Rect2 = _main.get_nav_bar().get_global_rect()
	var scroll: Control = _screen.get_node("Layout/Scroll")
	assert_lte(scroll.get_global_rect().end.y, nav.position.y)


func test_a_tap_on_a_placed_monster_sends_it_to_the_bench() -> void:
	await _open(OWNED, [{"monster_id": "ember_fox", "row": 0, "col": 0},
			{"monster_id": "tide_sprite", "row": 0, "col": 1}])
	_screen.get_cell(Vector2i(0, 0)).tapped.emit()
	assert_eq(_screen.get_cell_monster(Vector2i(0, 0)), "")
	assert_eq(_screen.get_cell(Vector2i(0, 0)).text, "Vide")
	assert_eq(_screen.get_cell_monster(Vector2i(0, 1)), "tide_sprite")
	assert_eq(_state.get_updated_at(), NOW + 50)
	assert_eq(_screen.get_status_text("ember_fox"), "Au banc")


func test_a_long_press_then_a_tap_moves_a_monster() -> void:
	await _open(OWNED, [{"monster_id": "ember_fox", "row": 0, "col": 0,
			"orders": {"target": "weakest"}}])
	_screen.get_cell(Vector2i(0, 0)).long_pressed.emit()
	assert_eq(_screen.get_selected_cell(), Vector2i(0, 0))
	assert_true(_screen.get_cell(Vector2i(0, 0)).button_pressed)
	_screen.get_cell(Vector2i(1, 2)).pressed.emit()
	assert_eq(_screen.get_cell_monster(Vector2i(1, 2)), "ember_fox")
	assert_eq(_screen.get_cell_monster(Vector2i(0, 0)), "")
	assert_eq(_state.get_team()[0]["orders"], {"target": "weakest"})
	assert_eq(_screen.get_selected_cell(), Vector2i(-1, -1))


func test_a_long_press_then_a_tap_on_an_occupied_slot_swaps() -> void:
	await _open(OWNED, [{"monster_id": "ember_fox", "row": 0, "col": 0},
			{"monster_id": "tide_sprite", "row": 0, "col": 1}])
	_screen.hold_cell(Vector2i(0, 0))
	_screen.tap_cell(Vector2i(0, 1))
	assert_eq(_screen.get_cell_monster(Vector2i(0, 1)), "ember_fox")
	assert_eq(_screen.get_cell_monster(Vector2i(0, 0)), "tide_sprite")


func test_the_slots_pulse_while_a_monster_is_picked_up() -> void:
	await _open(OWNED, [{"monster_id": "ember_fox", "row": 0, "col": 0}])
	Motion.set_reduced(false)
	_screen.hold_cell(Vector2i(0, 0))
	assert_true(_screen.is_pulsing())
	_screen.cancel_move()
	assert_false(_screen.is_pulsing())
	assert_eq(_screen.get_cell(Vector2i(1, 1)).modulate, Color.WHITE)


func test_a_tap_elsewhere_or_on_the_same_slot_cancels() -> void:
	await _open(OWNED, [{"monster_id": "ember_fox", "row": 0, "col": 0}])
	watch_signals(_state)
	_screen.hold_cell(Vector2i(0, 0))
	_screen.tap_cell(Vector2i(0, 0))
	assert_eq(_screen.get_selected_cell(), Vector2i(-1, -1))
	_screen.hold_cell(Vector2i(0, 0))
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(5, 5)
	_screen._input(press)
	assert_eq(_screen.get_selected_cell(), Vector2i(-1, -1))
	assert_eq(_screen.get_cell_monster(Vector2i(0, 0)), "ember_fox")
	assert_signal_not_emitted(_state, "changed")


func test_holding_an_empty_slot_picks_nothing() -> void:
	await _open(OWNED, [{"monster_id": "ember_fox", "row": 0, "col": 0}])
	_screen.hold_cell(Vector2i(1, 1))
	_screen.tap_cell(Vector2i(1, 1))
	assert_eq(_screen.get_selected_cell(), Vector2i(-1, -1))
	assert_eq(_screen.get_cell_monster(Vector2i(0, 0)), "ember_fox")


func test_the_team_power_is_the_core_one() -> void:
	await _open()
	assert_eq(_screen.get_power_text(), "Puissance : 0")
	_tap("ember_fox")
	assert_eq(_screen.get_power_text(),
			"Puissance : %s" % NumberFormat.compact(_screen.get_power_of("ember_fox")))
	assert_gt(_screen.get_power_of("ember_fox"), 0)


func test_cards_sort_by_power_element_and_role() -> void:
	await _open()
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	_screen.sort_by("power")
	var powers: Array = _screen.get_row_ids().map(_screen.get_power_of)
	var sorted_powers := powers.duplicate()
	sorted_powers.sort()
	sorted_powers.reverse()
	assert_eq(powers, sorted_powers)
	for case: Array in [["element", MonsterDef.ELEMENTS], ["role", MonsterDef.ROLES]]:
		_screen.sort_by(case[0])
		var ranks: Array = _screen.get_row_ids().map(func(id: String) -> int:
			return (case[1] as Array).find(catalog.get_def(id).get(case[0])))
		var expected := ranks.duplicate()
		expected.sort()
		assert_eq(ranks, expected, case[0])


func test_cards_filter_by_element_or_role() -> void:
	await _open()
	_screen.filter_by("flame")
	assert_eq(_screen.get_row_ids(), ["ember_fox"])
	assert_false(_screen.get_row("tide_sprite").visible)
	_screen.filter_by("")
	assert_eq(_screen.get_row_ids().size(), OWNED.size())
	var role: String = MonsterCatalog.load_from(DataLoader.new()).get_def("granite_ram").role
	_screen.filter_by(role)
	assert_has(_screen.get_row_ids(), "granite_ram")


func test_back_returns_home() -> void:
	await _open()
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(_main.is_home_shown())
	assert_false(_screen.visible)
	assert_eq(_quits, 0)


func test_a_card_opens_its_panel_with_stats() -> void:
	await _open()
	watch_signals(_state)
	_screen.get_row("ember_fox").pressed.emit()
	var panel := _screen.get_panel()
	assert_true(panel.visible)
	assert_signal_not_emitted(_state, "changed")
	assert_string_contains(panel.get_stats_text(), "PV ")
	assert_eq(panel.get_skill_cards().size(), 2)
	assert_eq(panel.get_toggle_button().text, "Équiper")
	panel.get_toggle_button().pressed.emit()
	assert_false(panel.visible)
	_screen.get_row("ember_fox").pressed.emit()
	assert_eq(panel.get_toggle_button().text, "Retirer")
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(panel.visible)
	assert_true(_screen.visible)


func test_details_open_the_sheet_and_back_returns_to_the_team() -> void:
	await _open()
	_screen.get_row("ember_fox").pressed.emit()
	_screen.get_panel().get_details_button().pressed.emit()
	assert_true(_main.get_grimoire().is_sheet_open())
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(_screen.visible)
	assert_false(_main.get_grimoire().visible)


func test_the_dragged_monster_shows_above_the_finger() -> void:
	var preview := DragPreview.new("ember_fox", "flame")
	add_child_autofree(preview)
	var picture := preview.portrait
	assert_eq(picture.size, DragPreview.SIZE)
	assert_eq(picture.position, Vector2(-picture.size.x / 2.0, -picture.size.y - DragPreview.GAP))
	assert_lte(picture.position.y + picture.size.y, -16.0, "never under the finger")
	assert_lt(picture.modulate.a, 1.0)


func test_the_cell_under_the_finger_is_the_drop_target() -> void:
	await _open(OWNED, [{"monster_id": "ember_fox", "row": 0, "col": 0}])
	await wait_process_frames(2)
	var cell := Vector2i(1, 1)
	var point := _screen.get_cell(cell).get_global_rect().get_center()
	assert_eq(_screen.cell_at(point), cell)
	_screen.highlight_drop_at(point)
	assert_eq(_screen.get_drop_target(), cell)
	_screen.highlight_drop_at(Vector2(-10, -10))
	assert_eq(_screen.get_drop_target(), TeamScreen.NO_CELL)
	_screen.highlight_drop_at(point)
	_screen.notification(Node.NOTIFICATION_DRAG_END)
	assert_eq(_screen.get_drop_target(), TeamScreen.NO_CELL, "gone with the drag")


func test_drags_place_swap_replace_and_bench() -> void:
	await _open(OWNED, [{"monster_id": "ember_fox", "row": 0, "col": 0}])
	_screen.drop_on_cell(Vector2i(1, 1), _screen.card_drag("tide_sprite"))
	assert_eq(_screen.get_cell_monster(Vector2i(1, 1)), "tide_sprite")
	_screen.drop_on_cell(Vector2i(0, 0), _screen.cell_drag(Vector2i(1, 1)))
	assert_eq(_screen.get_cell_monster(Vector2i(0, 0)), "tide_sprite")
	assert_eq(_screen.get_cell_monster(Vector2i(1, 1)), "ember_fox")
	_screen.drop_on_cell(Vector2i(1, 1), _screen.card_drag("granite_ram"))
	assert_eq(_screen.get_cell_monster(Vector2i(1, 1)), "granite_ram")
	assert_false("ember_fox" in _team_ids())
	_screen.drop_on_bench(_screen.cell_drag(Vector2i(1, 1)))
	assert_eq(_team_ids(), ["tide_sprite"])
	_screen.drop_on_bench(_screen.card_drag("moss_toad"))
	assert_eq(_team_ids(), ["tide_sprite"])
	assert_eq(_screen.cell_drag(Vector2i(1, 2)), {})


func test_a_full_team_refuses_a_drop_on_a_free_cell() -> void:
	await _open()
	for id: String in OWNED.slice(0, 5):
		_tap(id)
	_screen.drop_on_cell(Vector2i(1, 2), _screen.card_drag("moss_toad"))
	assert_false("moss_toad" in _team_ids())
	assert_eq(_screen.get_hint_text(), "Équipe complète : retirez d'abord un monstre.")


func test_the_team_shows_what_it_brings() -> void:
	await _open()
	assert_eq(_screen.get_synergies_text(), "")
	_tap("ember_fox")
	assert_string_contains(_screen.get_synergies_text(), "Éléments : Flamme")
	assert_string_contains(_screen.get_synergies_text(), "Fort contre : Sylve")


func test_only_upgradable_monsters_are_marked() -> void:
	await _open()
	assert_false(_screen.has_upgrade_badge("ember_fox"))
	_state.add_fragments("ember_fox", 100, NOW)
	_state.add_essence("flame", 100, NOW)
	_screen.show_state(_state)
	assert_true(_screen.has_upgrade_badge("ember_fox"))
	assert_false(_screen.has_upgrade_badge("tide_sprite"))


func test_synergies_and_terms_wait_behind_their_button() -> void:
	await _open()
	assert_false(_screen.get_synergy_button().visible)
	_tap("ember_fox")
	assert_false(_screen.are_details_shown())
	_screen.get_synergy_button().button_pressed = true
	assert_true(_screen.are_details_shown())


func test_the_panel_fits_the_screen_with_the_longest_names() -> void:
	await _open()
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	for id: String in OWNED:
		_screen.open_panel(id)
		await wait_process_frames(2)
		var panel := _screen.get_panel()
		assert_true(screen.encloses(panel.get_close_button().get_global_rect()), id)
		assert_true(screen.encloses(panel.get_skill_cards()[0].get_global_rect()), id)


func test_auto_fills_an_empty_team_at_once() -> void:
	await _open()
	_screen.get_auto_button().pressed.emit()
	assert_eq(_state.get_team().size(), 5)
	assert_false(_screen.is_auto_confirming())
	var ids := _state.get_team().map(func(unit: Dictionary) -> String: return unit["monster_id"])
	assert_does_not_have(ids, "ember_fox", "the weakest of six stays out (levels 1 to 6)")


func test_auto_asks_twice_before_replacing_a_team() -> void:
	await _open(OWNED, [{"monster_id": "ember_fox", "row": 0, "col": 0}])
	_screen.get_auto_button().pressed.emit()
	assert_true(_screen.is_auto_confirming())
	assert_eq(_state.get_team().size(), 1, "the first press changes nothing")
	assert_string_contains(_screen.get_auto_button().text, "Remplacer")
	_screen.get_auto_button().pressed.emit()
	assert_eq(_state.get_team().size(), 5)
	assert_false(_screen.is_auto_confirming())
	assert_eq(_screen.get_auto_button().text, "Auto")


func test_the_question_lapses_by_itself() -> void:
	await _open(OWNED, [{"monster_id": "ember_fox", "row": 0, "col": 0}])
	_screen.get_auto_button().pressed.emit()
	_screen._auto_timer.timeout.emit()
	assert_false(_screen.is_auto_confirming())
	_screen.get_auto_button().pressed.emit()
	assert_eq(_state.get_team().size(), 1, "it asks again")
