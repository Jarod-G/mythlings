extends GutTest
## E7-1: home → placement → combat → result → replay or home, Android back on every screen, and
## the M1 exit criterion: changing a placement changes the result.

const MAIN := "res://scenes/main.tscn"
## Cells of the roster, in PrototypeEncounter.ROSTER order. Both layouts differ only by the fox
## and the ram trading places.
const LOSING := [Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 2)]
const WINNING := [Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 2)]

var _main: Control
var _quits := 0


func before_each() -> void:
	_quits = 0
	_main = load(MAIN).instantiate()
	_main.quit_app = func() -> void: _quits += 1
	# No save: the developer's own file is never touched.
	_main.player = PlayerState.new_game(int(Time.get_unix_time_from_system()))
	add_child_autofree(_main)


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _place(cells: Array) -> void:
	var placement: PlacementScreen = _main.get_placement()
	for i in cells.size():
		placement.drop(placement.get_cell(cells[i].x, cells[i].y), i)


## Plays the fight to its end and returns the outcome shown.
func _finish_fight() -> String:
	var fight: FightScreen = _main.get_fight()
	fight.result_delay = 0.0
	fight.get_replay().step(1000.0)
	assert_true(fight.get_result_screen().visible)
	return fight.get_result_screen().get_outcome_text()


func _fight_with(cells: Array) -> String:
	_main.get_play_button().pressed.emit()
	_place(cells)
	_main.get_placement().get_confirm_button().pressed.emit()
	return _finish_fight()


func test_starts_on_home() -> void:
	assert_true(_main.is_home_shown())
	assert_string_starts_with(_main.get_play_button().text, "Jouer")
	assert_null(_main.get_fight())


func test_play_leads_to_placement_then_fight_then_result() -> void:
	_main.get_play_button().pressed.emit()
	assert_false(_main.is_home_shown())
	assert_true(_main.get_placement().visible)
	_place(WINNING)
	_main.get_placement().get_confirm_button().pressed.emit()
	assert_false(_main.get_placement().visible)
	assert_not_null(_main.get_fight())
	assert_false(_main.get_fight().get_result_screen().visible)
	_finish_fight()


func test_changing_the_placement_changes_the_result() -> void:
	assert_eq(_fight_with(LOSING), "Défaite")
	_back()
	assert_eq(_fight_with(WINNING), "Victoire !")


func test_replay_from_the_result_replays_the_same_fight() -> void:
	var outcome := _fight_with(WINNING)
	var first: Dictionary = _main.get_fight().get_log().duplicate(true)
	_main.get_fight().get_result_screen().get_replay_button().pressed.emit()
	assert_eq_deep(_main.get_fight().get_log(), first)
	assert_eq(_finish_fight(), outcome)


func test_home_from_the_result() -> void:
	_fight_with(WINNING)
	_main.get_fight().get_result_screen().get_home_button().pressed.emit()
	assert_true(_main.is_home_shown())
	assert_null(_main.get_fight())


func test_the_team_is_kept_after_a_fight() -> void:
	_fight_with(WINNING)
	_main.get_fight().get_result_screen().get_home_button().pressed.emit()
	_main.get_play_button().pressed.emit()
	var placement: PlacementScreen = _main.get_placement()
	assert_eq(placement.board.cell_of(0), WINNING[0])
	assert_false(placement.get_confirm_button().disabled)


func test_edit_team_returns_to_placement_with_the_same_team_and_orders() -> void:
	_main.get_play_button().pressed.emit()
	_place(LOSING)
	var placement: PlacementScreen = _main.get_placement()
	placement.tap(placement.get_cell(LOSING[0].x, LOSING[0].y))
	placement.set_order("target", "weakest")
	placement.get_confirm_button().pressed.emit()
	var first: Dictionary = _main.get_fight().get_log().duplicate(true)
	_finish_fight()
	_main.get_fight().get_result_screen().get_edit_team_button().pressed.emit()
	assert_null(_main.get_fight())
	assert_true(placement.visible)
	assert_same(_main.get_placement(), placement)
	for i in LOSING.size():
		assert_eq(placement.board.cell_of(i), LOSING[i], "monster %d" % i)
	assert_eq(placement.board.order_of(0, "target"), "weakest")
	placement.get_confirm_button().pressed.emit()
	assert_eq_deep(_main.get_fight().get_log(), first)


func test_back_on_the_result_returns_to_placement() -> void:
	_fight_with(WINNING)
	_back()
	assert_null(_main.get_fight())
	assert_true(_main.get_placement().visible)


func test_quitting_a_running_fight_returns_to_placement() -> void:
	_main.get_play_button().pressed.emit()
	_place(WINNING)
	_main.get_placement().get_confirm_button().pressed.emit()
	_back()
	assert_true(_main.get_fight().get_pause_popup().visible, "back pauses first (E10-28)")
	_main.get_fight().get_pause_popup().get_quit_button().pressed.emit()
	assert_null(_main.get_fight())
	assert_true(_main.get_placement().visible)


func test_back_on_placement_closes_the_selection_then_goes_home() -> void:
	_main.get_play_button().pressed.emit()
	var placement: PlacementScreen = _main.get_placement()
	placement.tap(placement.get_bench_slot(0))
	_back()
	assert_eq(placement.get_selected(), -1)
	assert_true(placement.visible)
	_back()
	assert_true(_main.is_home_shown())
	assert_false(placement.visible)
	assert_eq(_quits, 0)


func test_back_on_home_quits() -> void:
	assert_false(get_tree().quit_on_go_back, "back is handled by the game")
	_back()
	assert_eq(_quits, 1)


func test_home_targets_are_big_and_apart() -> void:
	await wait_process_frames(3)
	var play: Rect2 = _main.get_play_button().get_global_rect()
	var nav: Control = _main.get_nav_bar()
	assert_gte(play.size.y, 48.0)
	assert_false(play.grow(7.9).intersects(nav.get_global_rect()))
