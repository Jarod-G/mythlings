extends GutTest
## E2-4: the fight shows its result, and replaying the same input gives the same result.

const SCENE := "res://scenes/fight/fight_screen.tscn"

var _screen: FightScreen


func before_each() -> void:
	_screen = load(SCENE).instantiate()
	_screen.result_delay = 0.0
	add_child_autofree(_screen)


func _input_of(enemy_level: int = 1) -> Dictionary:
	var player := []
	var enemy := []
	for i in 5:
		player.append({"monster_id": "ember_fox", "level": 1, "row": i / 3, "col": i % 3})
		enemy.append({"monster_id": "hollow_slime", "source": "enemies", "level": enemy_level,
				"row": i / 3, "col": i % 3})
	return {"version": 1, "mode": "tower", "seed": 42, "teams": {"player": player, "enemy": enemy}}


func _start(input: Dictionary) -> bool:
	return _screen.start(input, FightScreen.load_engine(), FightScreen.load_elements())


func _finish() -> void:
	_screen.get_replay().step(1000.0)


func test_result_shows_only_once_the_replay_is_over() -> void:
	assert_true(_start(_input_of()))
	assert_false(_screen.get_result_screen().visible)
	_finish()
	assert_true(_screen.get_result_screen().visible)
	assert_eq(_screen.get_result_screen().get_outcome_text(), "Victoire !")


func test_replay_gives_the_same_log_and_result() -> void:
	_start(_input_of())
	var first_log := _screen.get_log().duplicate(true)
	_finish()
	var outcome := _screen.get_result_screen().get_outcome_text()
	_screen.get_result_screen().get_replay_button().pressed.emit()
	assert_false(_screen.get_result_screen().visible)
	assert_eq_deep(_screen.get_log(), first_log)
	_finish()
	assert_eq(_screen.get_result_screen().get_outcome_text(), outcome)


func test_changing_the_given_input_after_start_does_not_change_the_replay() -> void:
	var input := _input_of()
	_start(input)
	var first_log := _screen.get_log().duplicate(true)
	input["teams"]["enemy"][0]["level"] = 50
	_screen.play()
	assert_eq_deep(_screen.get_log(), first_log)


func test_skip_is_offered_only_after_a_win() -> void:
	_start(_input_of())
	assert_false(_screen.get_replay().get_skip_button().visible)
	_finish()
	_screen.play()
	assert_true(_screen.get_replay().get_skip_button().visible)


func test_a_defeat_is_shown_and_does_not_unlock_skip() -> void:
	var input := _input_of()
	input["teams"]["enemy"] = [{"monster_id": "cinder_titan", "source": "enemies", "level": 50,
			"row": 0, "col": 1}]
	_start(input)
	_finish()
	assert_eq(_screen.get_result_screen().get_outcome_text(), "Défaite")
	_screen.play()
	assert_false(_screen.get_replay().get_skip_button().visible)


func test_an_invalid_input_is_refused() -> void:
	var input := _input_of()
	input["teams"]["player"].pop_back()
	assert_false(_start(input))
	assert_push_error("FightScreen")
	assert_false(_screen.get_result_screen().visible)


func test_a_pending_result_is_dropped_when_the_fight_restarts() -> void:
	_screen.result_delay = 0.05
	_start(_input_of())
	_finish()
	_screen.play()
	await wait_seconds(0.15)
	assert_false(_screen.get_result_screen().visible)
