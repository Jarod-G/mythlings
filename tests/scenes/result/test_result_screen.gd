extends GutTest
## E2-4: the result screen shows the outcome of the C1 `end` event and a main Replay button and a Home button.

const SCENE := "res://scenes/result/result_screen.tscn"

var _screen: ResultScreen


func before_each() -> void:
	_screen = load(SCENE).instantiate()
	add_child_autofree(_screen)


func test_outcome_comes_from_the_end_event() -> void:
	for case: Array in [["player", "Victoire"], ["enemy", "Défaite"], ["none", "Temps écoulé"]]:
		_screen.show_result({"type": "end", "winner": case[0]})
		assert_eq(_screen.get_outcome_text(), case[1], case[0])


func test_replay_is_the_main_button_and_home_the_secondary_one() -> void:
	var buttons := _screen.find_children("*", "BaseButton", true, false)
	assert_eq(buttons.size(), 2)
	var button := _screen.get_replay_button()
	assert_eq(button.text, "Rejouer")
	assert_eq(button.theme_type_variation, &"PrimaryButton")
	assert_gte(button.size.y, 48.0)
	assert_eq(_screen.get_home_button().text, "Accueil")
	assert_eq(_screen.get_home_button().theme_type_variation, &"")
	assert_gte(_screen.get_home_button().size.y, 48.0)


func test_pressing_home_asks_for_home() -> void:
	watch_signals(_screen)
	_screen.get_home_button().pressed.emit()
	assert_signal_emit_count(_screen, "home_requested", 1)
	assert_signal_not_emitted(_screen, "replay_requested")


func test_replay_button_is_at_the_bottom_center() -> void:
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	_screen.reparent(frame, false)
	await wait_process_frames(2)
	var rect := _screen.get_replay_button().get_global_rect()
	assert_almost_eq(rect.get_center().x, 180.0, 1.0)
	assert_gt(rect.get_center().y, 560.0)


func test_pressing_replay_asks_for_a_replay() -> void:
	watch_signals(_screen)
	_screen.get_replay_button().pressed.emit()
	assert_signal_emit_count(_screen, "replay_requested", 1)
