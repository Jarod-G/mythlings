extends GutTest
## E5-4: the Well as one vertical path, then placement and the floor's fight.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control
var _screen: WellScreen
var _state: PlayerState


## Opens the Well tab for a player of `rank` who cleared `cleared` floors.
func _open(cleared := 0, level := 30, team_size := 5, rank := 5) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": level, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		if i < team_size:
			data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	data["well"]["floor"] = cleared
	_state = PlayerState.from_dict(data)
	assert_not_null(_state)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.show_tab("well")
	_screen = _main.get_well()
	await wait_process_frames(4)


func _start() -> PlacementScreen:
	_screen.get_fight_button().pressed.emit()
	return _main.get_placement()


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _assert_in_view(number: int) -> void:
	var view := _screen.get_scroll().get_global_rect()
	assert_true(view.encloses(_screen.get_step(number).get_global_rect()), "floor %d" % number)


func test_one_path_of_every_floor() -> void:
	await _open()
	assert_eq(_screen.get_step_count(), 50)
	assert_almost_eq(_screen.get_step(2).position.y, _screen.get_step(1).get_rect().end.y, 0.1)


func test_the_current_floor_is_in_view() -> void:
	for cleared: int in [0, 24, 49]:
		await _open(cleared)
		_assert_in_view(cleared + 1)


func test_cleared_current_and_coming_floors() -> void:
	await _open(2)
	assert_string_contains(_screen.get_step(2).get_text(), "Franchi")
	assert_string_contains(_screen.get_step(3).get_text(), "Vous êtes ici")
	assert_eq(_screen.get_step(4).get_text(), "Étage 4")


func test_guardians_show_their_rewards() -> void:
	await _open()
	var text := _screen.get_step(10).get_text()
	for part in ["Gardien", "1000 · 10", tr("monster.bennu_phoenix.name")]:
		assert_string_contains(text, part)


func test_locked_before_rank_5_with_the_condition() -> void:
	await _open(0, 30, 5, 4)
	_main.show_tab("events")
	var hub: EventsScreen = _main.get_events()
	assert_true(hub.get_card("well").disabled)
	assert_string_contains(hub.get_card_text("well"), "Rang de Conteur 5")


func test_an_incomplete_team_cannot_start() -> void:
	await _open(0, 30, 4)
	assert_true(_screen.get_fight_button().disabled)
	assert_string_contains(_screen.get_hint_text(), "5 monstres")


func test_nothing_left_after_the_last_floor() -> void:
	await _open(50)
	assert_true(_screen.get_fight_button().disabled)
	_assert_in_view(50)


func test_a_floor_opens_placement_then_fight() -> void:
	await _open()
	var placement := _start()
	assert_true(placement.visible)
	assert_false(_screen.visible)
	assert_true(placement.board.is_complete())
	var team := _state.get_team()
	placement.drop(placement.get_cell(1, 2), 0)
	placement.confirm()
	assert_not_null(_main.get_fight())
	assert_eq(_state.get_well_floor(), 1)
	assert_eq(_state.get_team(), team, "a puzzle placement is not saved as the team")


func test_after_a_win_edit_team_returns_to_the_well() -> void:
	await _open()
	_start().confirm()
	_main.get_fight().get_replay().skip_to_result()
	_back()
	assert_null(_main.get_fight())
	assert_true(_screen.visible)
	assert_string_contains(_screen.get_fight_button().text, "2")


func test_a_win_offers_the_next_floor_with_the_same_board() -> void:
	await _open()
	var placement := _start()
	placement.drop(placement.get_cell(1, 2), 0)
	placement.confirm()
	var result: ResultScreen = _main.get_fight().get_result_screen()
	assert_true(result.get_next_button().visible)
	assert_string_contains(result.get_next_button().text, "2")
	assert_false(result.get_edit_team_button().visible)
	assert_eq(result.get_leave_button().text, tr("ui.result.back"))
	result.get_next_button().pressed.emit()
	assert_null(_main.get_fight())
	assert_true(placement.visible)
	assert_eq(placement.board.monster_at(1, 2), 0)
	placement.confirm()
	assert_eq(_state.get_well_floor(), 2)


func test_the_back_button_of_a_win_returns_to_the_well() -> void:
	await _open()
	_start().confirm()
	_main.get_fight().get_result_screen().get_leave_button().pressed.emit()
	assert_null(_main.get_fight())
	assert_true(_screen.visible)


func test_the_last_floor_offers_no_next_one() -> void:
	await _open(49, 60)
	_start().confirm()
	assert_eq(_state.get_well_floor(), 50)
	var result: ResultScreen = _main.get_fight().get_result_screen()
	assert_false(result.get_next_button().visible)
	assert_eq(result.get_leave_button().text, tr("ui.result.back"))


func test_a_defeat_offers_no_next_floor() -> void:
	await _open(48, 1)
	_start().confirm()
	var result: ResultScreen = _main.get_fight().get_result_screen()
	assert_false(result.get_next_button().visible)
	assert_true(result.get_edit_team_button().visible)


func test_after_a_defeat_the_board_is_kept() -> void:
	await _open(48, 1)
	var placement := _start()
	placement.drop(placement.get_cell(1, 2), 0)
	placement.confirm()
	_main.get_fight().get_replay().skip_to_result()
	_back()
	assert_true(placement.visible)
	assert_eq(placement.board.monster_at(1, 2), 0)
	assert_eq(_state.get_well_floor(), 48)


## #796: a floor has a fixed seed, so "Réessayer" opens the placement.
func test_retrying_a_lost_floor_opens_the_placement() -> void:
	await _open(48, 1)
	var placement := _start()
	placement.confirm()
	_main.get_fight().get_replay().skip_to_result()
	_main.get_fight().get_result_screen().get_retry_button().pressed.emit()
	await wait_process_frames(2)
	assert_true(placement.visible)
	assert_null(_main.get_fight())


func test_back_goes_up_one_screen() -> void:
	await _open()
	_start()
	_back()
	assert_true(_screen.visible)
	_back()
	assert_false(_screen.visible)
	assert_eq(_main.get_nav_bar().get_current(), "events")
	_back()
	assert_true(_main.is_home_shown())
