extends GutTest
## E17-12: the tower screen of the lost echoes.

const NOW := 1796083200

var _screen: LostEchoesScreen
var _state: PlayerState


func before_each() -> void:
	_screen = LostEchoesScreen.new()
	_screen.clock = func() -> int: return NOW
	_screen.setup(DataLoader.new())
	add_child_autofree(_screen)
	_state = PlayerState.new_game(NOW)


func _cleared(floor_number: int) -> void:
	_state.save_side_game(LostEchoes.GAME_ID,
			{"week": Titan.week_of(GameDay.of(NOW)), "floor": floor_number}, {}, [], NOW)


func test_a_new_week_starts_at_the_first_floor() -> void:
	_screen.show_state(_state)
	assert_eq(_screen.get_floor_count(), 10)
	assert_eq(_screen.get_fight_button().text, "Affronter l'étage 1")
	assert_false(_screen.get_floor_button(1).disabled)
	assert_true(_screen.get_floor_button(2).disabled)
	assert_string_starts_with(_screen.get_modifier_text(), "Cette semaine : ")


func test_the_current_floor_asks_for_the_placement() -> void:
	_cleared(3)
	_screen.show_state(_state)
	watch_signals(_screen)
	assert_true(_screen.get_floor_button(3).disabled)
	_screen.get_floor_button(4).pressed.emit()
	_screen.get_fight_button().pressed.emit()
	assert_signal_emit_count(_screen, "place_requested", 2)


func test_the_current_floor_text_is_dark_on_the_amber_button() -> void:
	_screen.show_state(_state)
	var label: Label = _screen.get_floor_button(1).find_children("*", "Label", true, false)[0]
	assert_eq(label.get_theme_color(&"font_color"), UiPalette.PRIMARY_TEXT)
	assert_eq(label.get_theme_constant(&"outline_size"), 0)


func test_a_finished_tower_offers_no_fight() -> void:
	_cleared(10)
	_screen.show_state(_state)
	assert_true(_screen.get_fight_button().disabled)


func test_the_placement_greys_the_forbidden_monsters() -> void:
	var rules := LostEchoes.load_from(DataLoader.new())
	var when := NOW
	while rules.modifier_of(Titan.week_of(GameDay.of(when)))["banned_role"] != "guardian":
		when += 7 * 86400
	var data := _state.to_dict()
	data["monsters"]["granite_ram"] = {"level": 5, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	var main: Control = load("res://scenes/main.tscn").instantiate()
	main.player = PlayerState.from_dict(data)
	main.clock = func() -> int: return when
	main.quit_app = func() -> void: pass
	add_child_autofree(main)
	main.show_tab("lost_echoes")
	assert_true(main.get_lost_echoes().visible)
	main.show_lost_echoes_placement()
	var placement: Control = main.find_children("*", "PlacementScreen", false, false)[0]
	assert_string_starts_with(placement.get_notice(), "Cette semaine : ")
	placement.open_picker(0, 0)
	var rows: Array = placement.get_picker_rows().filter(func(row: Button) -> bool: return row.disabled)
	assert_eq(rows.size(), 1)
	assert_string_contains(rows[0].find_child("Level", true, false).text, "Rôle interdit")


func test_the_events_tab_stays_lit_on_the_tower() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	main.player = _state
	main.clock = func() -> int: return NOW
	main.quit_app = func() -> void: pass
	add_child_autofree(main)
	main.show_tab("lost_echoes")
	assert_eq(main.get_nav_bar().get_current(), "events")


## #732: cleared floors are marked and empty, enemies never leave the sides of the tower.
func test_the_floors_show_their_state_and_their_enemies_inside() -> void:
	_cleared(3)
	_screen.show_state(_state)
	await wait_process_frames(2)
	assert_eq(_screen.get_floor_button(3).get_kind(), EchoFloor.Kind.CLEARED)
	assert_string_contains(_screen.get_floor_button(3).get_plate_text(), "Franchi")
	assert_eq(_screen.get_floor_button(3).find_children("*", "MonsterPortrait", true, false).size(), 0)
	assert_eq(_screen.get_floor_button(4).get_kind(), EchoFloor.Kind.CURRENT)
	assert_eq(_screen.get_floor_button(5).get_kind(), EchoFloor.Kind.AHEAD)
	for number in range(4, 11):
		var row := _screen.get_floor_button(number)
		assert_gte(row.size.y, 44.0)
		var enemies := row.find_children("*", "MonsterPortrait", true, false)
		assert_between(enemies.size(), 1, 5, str(number))
		for enemy: Control in enemies:
			assert_true(row.get_global_rect().position.x <= enemy.get_global_rect().position.x
					and row.get_global_rect().end.x >= enemy.get_global_rect().end.x, str(number))


func test_nothing_goes_past_the_screen_and_the_plates_are_whole() -> void:
	_screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_screen.size = Vector2(360, 560)
	_screen.show_state(_state)
	await wait_process_frames(3)
	var bounds := _screen.get_global_rect()
	for node: Control in _screen.find_children("*", "PanelContainer", true, false) \
			+ [_screen.get_fight_button()]:
		if node.is_visible_in_tree():
			var rect := node.get_global_rect()
			assert_true(rect.position.x >= bounds.position.x and rect.end.x <= bounds.end.x, str(rect))
	for number in [1, 2, 10]:
		var row := _screen.get_floor_button(number)
		var plate := row.get_plate().get_global_rect()
		assert_true(row.get_global_rect().encloses(plate), "plate inside floor %d: %s in %s" % [number, plate, row.get_global_rect()])
		assert_almost_eq(plate.get_center().x, row.get_global_rect().get_center().x, 1.0)
