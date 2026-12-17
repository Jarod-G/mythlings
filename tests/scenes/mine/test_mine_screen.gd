extends GutTest
## E17-4: the mine screen (#656).

const MAIN := "res://scenes/main.tscn"
# 2026-12-07 12:00 UTC, a Monday.
const NOW := 1796644800

var _screen: MineScreen
var _state: PlayerState
var _mine: Mine
var _backs := 0


func before_each() -> void:
	Motion.set_reduced(true)
	_state = PlayerState.new_game(NOW)
	var loader := DataLoader.new()
	_mine = Mine.load_from(loader)
	_screen = MineScreen.new()
	_screen.clock = func() -> int: return NOW
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_screen)
	_screen.setup(loader)
	_screen.back_requested.connect(func() -> void: _backs += 1)
	_screen.show_state(_state)
	await wait_process_frames(2)


func after_each() -> void:
	Motion.set_reduced(false)


## Stores a mine of this week with `changes` over a fresh one, and shows it.
func _set_mine(changes: Dictionary) -> void:
	var entry := _mine.view(_state, GameDay.of(NOW))
	entry.merge(changes, true)
	assert_eq(_state.save_side_game(Mine.GAME_ID, entry, {}, [], NOW), PackedStringArray())
	_screen.show_state(_state)


func _entry() -> Dictionary:
	return _mine.view(_state, GameDay.of(NOW))


func _find(content: String, hard := false) -> int:
	var grid := _mine.layout(_entry()["week"])
	for i in grid.size():
		if grid[i]["content"] == content and (not hard or grid[i]["hard"]):
			return i
	return -1


func _hard_cell() -> int:
	var grid := _mine.layout(_entry()["week"])
	for i in grid.size():
		if grid[i]["hard"] and grid[i]["content"] == "":
			return i
	return -1


## The cells above `cell` in its column, so that it is next to an open one.
func _column_above(cell: int) -> Array:
	var cells := []
	for above in range(cell % _mine.width(), cell, _mine.width()):
		cells.append(above)
	return cells


func test_a_fresh_mine_offers_the_top_row_and_the_daily_picks() -> void:
	assert_eq(_screen.get_cells().size(), 84)
	assert_eq(_screen.get_picks_text(), "Pioches 12 / 36")
	assert_true(_screen.get_cell(3).is_ready_to_dig())
	assert_false(_screen.get_cell(10).is_ready_to_dig(), "second row, nothing open above")
	assert_false(_screen.get_cell(3).is_open())
	for tool_id: String in Mine.TOOLS:
		assert_true(_screen.get_tool_button(tool_id).disabled, tool_id)


func test_a_tap_digs_and_costs_a_pick() -> void:
	_screen.get_cell(3).pressed.emit()
	assert_true(_screen.get_cell(3).is_open())
	assert_eq(_entry()["picks"], 11)
	assert_eq(_screen.get_picks_text(), "Pioches 11 / 36")
	assert_true(_screen.get_cell(10).is_ready_to_dig(), "the cell below can be dug now")


func test_a_hard_rock_takes_two_picks() -> void:
	var rock := _hard_cell()
	assert_gt(rock, 0)
	_set_mine({"opened": _column_above(rock)})
	assert_true(_screen.get_cell(rock).is_hard())
	_screen.get_cell(rock).pressed.emit()
	assert_true(_screen.get_cell(rock).is_open())
	assert_eq(_entry()["picks"], 10)


func test_a_cell_out_of_reach_says_so_and_costs_nothing() -> void:
	_screen.get_cell(40).pressed.emit()
	assert_false(_screen.get_cell(40).is_open())
	assert_eq(_entry()["picks"], 12)
	assert_eq(_screen.get_hint_text(), "Creusez à côté d'une case ouverte.")


func test_without_picks_nothing_opens() -> void:
	_set_mine({"picks": 0})
	assert_eq(_screen.get_hint_text(), "Plus de pioches. Revenez demain.")
	_screen.get_cell(3).pressed.emit()
	assert_false(_screen.get_cell(3).is_open())
	assert_eq(_screen.get_hint_text(), "Plus de pioches. Revenez demain.")


func test_a_loot_cell_pays_and_the_chips_follow() -> void:
	var gold := _find("gold")
	_set_mine({"opened": _column_above(gold)})
	var before := _state.get_currency("gold")
	_screen.get_cell(gold).pressed.emit()
	assert_eq(_state.get_currency("gold"), before + 50)
	assert_eq(_screen.get_chip("gold").get_amount_text(), NumberFormat.compact(before + 50))
	assert_eq(_screen.get_cell(gold).get_icon_id(), "currency_gold", "open cells show their loot")


func test_a_found_tool_is_kept_and_used_on_a_cell() -> void:
	var dynamite := _find("dynamite")
	_set_mine({"opened": _column_above(dynamite)})
	_screen.get_cell(dynamite).pressed.emit()
	var button := _screen.get_tool_button("dynamite")
	assert_false(button.disabled)
	assert_eq(button.text, "×1")
	button.pressed.emit()
	button.button_pressed = true
	button.toggled.emit(true)
	assert_eq(_screen.get_armed_tool(), "dynamite")
	var target := 3 if dynamite % 7 != 3 else 4
	var picks: int = _entry()["picks"]
	_screen.get_cell(target).pressed.emit()
	assert_eq(_entry()["picks"], picks, "a tool takes no pick")
	assert_true(_screen.get_cell(target).is_open())
	assert_eq(_screen.get_armed_tool(), "", "put down after use")
	assert_true(_screen.get_tool_button("dynamite").disabled)


func test_the_lantern_shows_the_neighbours_without_opening_them() -> void:
	_set_mine({"tools": {"dynamite": 0, "drill": 0, "lantern": 1}})
	var button := _screen.get_tool_button("lantern")
	button.button_pressed = true
	button.toggled.emit(true)
	_screen.get_cell(3).pressed.emit()
	assert_gt(_entry()["revealed"].size(), 0)
	assert_false(_screen.get_cell(3).is_open())
	assert_eq(_entry()["tools"]["lantern"], 0)


func test_the_drill_opens_the_column_below() -> void:
	_set_mine({"tools": {"dynamite": 0, "drill": 1, "lantern": 0}})
	var button := _screen.get_tool_button("drill")
	button.button_pressed = true
	button.toggled.emit(true)
	_screen.get_cell(3).pressed.emit()
	for row in range(1, 11):
		assert_true(_screen.get_cell(row * 7 + 3).is_open(), "row %d" % row)


func test_a_page_of_the_book_shows_a_banner() -> void:
	var page := _find(Mine.PAGE)
	_set_mine({"opened": _column_above(page)})
	_screen.get_cell(page).pressed.emit()
	assert_true(_screen.is_banner_shown())
	assert_eq(_screen.get_banner_text(), "Une page du Livre du Conteur !")
	assert_eq(_state.get_book_pages().size(), 1)


func test_the_chest_stays_sealed_then_opens_with_a_reveal() -> void:
	var chest := _mine.chest_cell()
	_set_mine({"opened": [chest - 7]})
	_screen.get_cell(chest).pressed.emit()
	assert_false(_screen.get_cell(chest).is_open())
	assert_string_contains(_screen.get_hint_text(), "Le coffre s'ouvre après")
	assert_eq(_screen.get_cell(chest).get_icon_id(), "mine_chest", "the chest is always seen")
	var opened := range(_mine.chest_seal())
	opened.append(chest - 7)
	_set_mine({"opened": opened})
	var gold := _state.get_currency("gold")
	_screen.get_cell(chest).pressed.emit()
	assert_true(_screen.get_cell(chest).is_open())
	assert_not_null(_screen.get_chest_popup())
	assert_gte(_state.get_currency("gold"), gold + 500)
	_screen.get_chest_popup().get_button(0).pressed.emit()
	await wait_process_frames(2)
	assert_null(_screen.get_chest_popup())
	assert_eq(_screen.get_hint_text(), "Le coffre est ouvert. Nouvelle mine lundi.")


func test_back_asks_for_the_events_tab() -> void:
	_screen.get_back_button().pressed.emit()
	assert_eq(_backs, 1)


func test_the_events_card_opens_the_mine_and_back_returns() -> void:
	var main: Control = load(MAIN).instantiate()
	main.player = PlayerState.new_game(NOW)
	main.clock = func() -> int: return NOW
	main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(main)
	await wait_process_frames(2)
	main.show_tab("events")
	var events: EventsScreen = main.get_events()
	events.show_tab("weekly")
	assert_true("mine" in events.get_shown_ids())
	assert_string_contains(events.get_card_text("mine"), "Pioches 12 / 12")
	assert_string_contains(events.get_card_text("mine"), "Rangée 0 / 12")
	events.get_card("mine").pressed.emit()
	await wait_process_frames(2)
	assert_true(main.get_mine().visible)
	assert_false(events.visible)
	main.get_mine().back_requested.emit()
	await wait_process_frames(2)
	assert_true(events.visible)
	assert_false(main.get_mine().visible)
