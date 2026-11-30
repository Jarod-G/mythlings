extends GutTest
## E10-28: pausing a fight, restarting its replay and quitting it.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control
var _fight: FightScreen


func before_each() -> void:
	var state := PlayerState.new_game(NOW)
	StarterTeam.load_from(DataLoader.new()).grant(state, NOW)
	_main = load(MAIN).instantiate()
	_main.player = state
	_main.clock = func() -> int: return NOW
	add_child_autofree(_main)
	_main.show_campaign()
	_main.show_level_placement("dunes_01")
	_main.get_dialogue().skip()
	_main.get_placement().get_confirm_button().pressed.emit()
	_fight = _main.get_fight()
	_fight.get_replay().step(1.0)


func test_the_pause_button_freezes_the_fight() -> void:
	var replay := _fight.get_replay()
	assert_true(replay.get_pause_button().visible)
	assert_gte(replay.get_pause_button().custom_minimum_size.x, 48.0)
	replay.get_pause_button().pressed.emit()
	assert_true(_fight.get_pause_popup().visible)
	assert_true(replay.is_paused())
	assert_false(replay.can_process(), "popups, effects, moves and scenery stop with it")
	assert_false(replay.get_backdrop().can_process())
	var clock := replay.get_clock_text()
	replay.step(10.0)
	await wait_seconds(1.1)
	assert_eq(replay.get_clock_text(), clock)


func test_resume_goes_on_from_the_same_instant() -> void:
	var replay := _fight.get_replay()
	var clock := replay.get_clock_text()
	_fight.pause()
	_fight.get_pause_popup().get_resume_button().pressed.emit()
	assert_false(_fight.get_pause_popup().visible)
	assert_true(replay.can_process())
	assert_eq(replay.get_clock_text(), clock)
	replay.step(1.0)
	assert_ne(replay.get_clock_text(), clock)


func test_restart_plays_the_same_fight_from_the_start() -> void:
	var replay := _fight.get_replay()
	var first: Dictionary = _fight.get_log().duplicate(true)
	_fight.pause()
	_fight.get_pause_popup().get_restart_button().pressed.emit()
	assert_false(_fight.get_pause_popup().visible)
	assert_false(replay.is_paused())
	assert_eq(replay.get_clock_text(), "0:00")
	assert_eq_deep(_fight.get_log(), first)


func test_quit_goes_back_to_the_placement() -> void:
	watch_signals(_fight)
	_fight.pause()
	_fight.get_pause_popup().get_quit_button().pressed.emit()
	assert_signal_emitted(_fight, "edit_team_requested")
	assert_null(_main.get_fight())
	assert_true(_main.get_placement().visible)


func test_a_fight_that_took_an_attempt_asks_before_quitting() -> void:
	var popup := _fight.get_pause_popup()
	_fight.set_quit_confirmation(true)
	watch_signals(_fight)
	_fight.pause()
	popup.get_quit_button().pressed.emit()
	assert_true(popup.is_confirming())
	assert_signal_not_emitted(_fight, "edit_team_requested")
	popup.get_stay_button().pressed.emit()
	assert_false(popup.is_confirming())
	popup.get_quit_button().pressed.emit()
	popup.get_confirm_button().pressed.emit()
	assert_signal_emitted(_fight, "edit_team_requested")


func test_back_pauses_then_resumes() -> void:
	_main.go_back()
	assert_true(_fight.get_pause_popup().visible)
	assert_eq(_main.get_fight(), _fight)
	_main.go_back()
	assert_false(_fight.get_pause_popup().visible)
	assert_false(_fight.get_replay().is_paused())


func test_once_the_replay_is_over_there_is_nothing_to_pause() -> void:
	_fight.get_replay().skip_to_result()
	assert_false(_fight.get_replay().get_pause_button().visible)
	_main.go_back()
	assert_null(_main.get_fight(), "back leaves, as before")
