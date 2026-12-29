extends GutTest
## E2-5: orders set from the placement screen: 4 targets and 3 timings as icons, details on long
## press, passed to the core in the C1 input format.

const SCENE := "res://scenes/placement/placement_screen.tscn"
const IDS := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _screen: PlacementScreen
var _panel: OrderPanel


func before_each() -> void:
	_screen = load(SCENE).instantiate()
	add_child_autofree(_screen)
	var roster: Array[Dictionary] = []
	for id: String in IDS:
		roster.append({"monster_id": id, "level": 1})
	_screen.setup(roster)
	_panel = _screen.get_order_panel()


## Opens the panel of roster monster `index`: it is put on a cell first, then tapped.
func _select(index: int) -> void:
	var cell := _screen.board.cell_of(index)
	if cell == PlacementBoard.BENCH:
		_screen.drop(_screen.get_cell(index / 3, index % 3), index)
		cell = _screen.board.cell_of(index)
	_screen.tap(_screen.get_cell(cell.x, cell.y))


func _tap(value: String) -> void:
	var button := _panel.get_button(value)
	button.button_down.emit()
	button.pressed.emit()
	button.button_up.emit()


func test_panel_shows_only_while_a_monster_is_selected() -> void:
	assert_false(_panel.visible)
	_select(0)
	assert_true(_panel.visible)
	_select(0)
	assert_false(_panel.visible)


func test_every_c1_order_has_an_icon_button_with_a_word() -> void:
	var values := ["closest", "weakest", "back_row", "support", "asap", "boss_below_50", "ally_below_30"]
	assert_eq(_panel.find_children("*", "Button", true, false).size(), values.size())
	for value: String in values:
		var button := _panel.get_button(value)
		assert_not_null(button, value)
		assert_not_null(button.icon, value)
		assert_eq(button.text, "ui.order.%s.short" % value, value)
		assert_ne(tr(button.text), button.text, value)


func test_defaults_are_highlighted() -> void:
	_select(0)
	assert_eq(_panel.get_button("closest").theme_type_variation, &"SelectedButton")
	assert_eq(_panel.get_button("asap").theme_type_variation, &"SelectedButton")
	assert_eq(_panel.get_button("weakest").theme_type_variation, &"")


func test_a_tap_sets_the_order_of_the_selected_monster_only() -> void:
	_select(1)
	_tap("weakest")
	_tap("ally_below_30")
	assert_eq(_screen.get_selected(), 1, "still selected")
	assert_eq(_panel.get_button("weakest").theme_type_variation, &"SelectedButton")
	assert_eq(_screen.board.order_of(1, "target"), "weakest")
	assert_eq(_screen.board.order_of(1, "ultimate"), "ally_below_30")
	assert_eq(_screen.board.order_of(0, "target"), "closest")


func test_long_press_shows_the_detail_without_choosing() -> void:
	_select(0)
	var button := _panel.get_button("boss_below_50")
	button.button_down.emit()
	await wait_seconds(OrderButton.LONG_PRESS_SECONDS + 0.1)
	button.pressed.emit()
	button.button_up.emit()
	assert_eq(_panel.get_detail_text(), "Ultime : quand le boss passe sous 50 % de PV.")
	assert_eq(_screen.board.order_of(0, "ultimate"), "asap")


func test_a_short_press_shows_no_detail() -> void:
	_select(0)
	_tap("support")
	await wait_seconds(OrderButton.LONG_PRESS_SECONDS + 0.1)
	assert_eq(_panel.get_detail_text(), "")


func test_every_order_has_a_french_detail() -> void:
	for value: String in CombatLogValidator.TARGET_ORDERS + CombatLogValidator.ULTIMATE_ORDERS:
		assert_false(_panel.detail_of(value).begins_with("ui."), value)
	assert_string_contains(_panel.detail_of("ally_below_30"), "30 %")


func test_orders_reach_the_core_in_the_c1_format() -> void:
	_select(0)
	_tap("back_row")
	_tap("boss_below_50")
	_screen.tap(_screen.get_cell(0, 0))
	var cells := [Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 0), Vector2i(1, 1)]
	for i in cells.size():
		_select(i + 1)
		_screen.tap(_screen.get_cell(cells[i].x, cells[i].y))
	watch_signals(_screen)
	_screen.confirm()
	var team: Array = get_signal_parameters(_screen, "team_confirmed")[0]
	assert_eq(team[0]["orders"], {"target": "back_row", "ultimate": "boss_below_50"})
	var input := {"version": 1, "mode": "tower", "seed": 1, "teams": {"player": team,
			"enemy": [{"monster_id": "hollow_slime", "source": "enemies", "level": 1, "row": 0, "col": 0}]}}
	assert_eq(CombatLogValidator.new().validate_input(input), PackedStringArray())


func test_orders_survive_undo() -> void:
	_select(0)
	_tap("weakest")
	_screen.tap(_screen.get_cell(0, 0))
	_screen.board.undo()
	assert_eq(_screen.board.order_of(0, "target"), "weakest")


func test_unknown_orders_are_refused() -> void:
	assert_false(_screen.board.set_order(0, "target", "strongest"))
	assert_false(_screen.board.set_order(0, "mood", "asap"))
	assert_false(_screen.board.roster[0].has("orders"))


func test_order_targets_are_big_enough_and_stay_on_the_screen() -> void:
	_select(0)
	await wait_process_frames(3)
	var buttons := _panel.find_children("*", "Button", true, false)
	for i in buttons.size():
		var rect: Rect2 = buttons[i].get_global_rect()
		assert_gte(rect.size.x, 48.0)
		assert_gte(rect.size.y, 48.0)
		assert_true(_screen.get_global_rect().encloses(rect), buttons[i].value)
		for j in range(i + 1, buttons.size()):
			assert_false(rect.grow(7.9).intersects(buttons[j].get_global_rect()), "8 apart")
