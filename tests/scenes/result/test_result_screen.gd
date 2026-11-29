extends GutTest
## E2-4, E2-6: the result screen shows the outcome of the C1 `end` event, the main "Edit team" button,
## and the Replay and Home buttons above it.

const SCENE := "res://scenes/result/result_screen.tscn"

var _screen: ResultScreen


func before_each() -> void:
	_screen = load(SCENE).instantiate()
	add_child_autofree(_screen)


func test_outcome_comes_from_the_end_event() -> void:
	for case: Array in [["player", "Victoire"], ["enemy", "Défaite"], ["none", "Temps écoulé"]]:
		_screen.show_result({"type": "end", "winner": case[0]})
		assert_eq(_screen.get_outcome_text(), case[1], case[0])


func test_edit_team_is_the_main_button_and_the_others_secondary() -> void:
	var buttons := _screen.find_children("*", "BaseButton", true, false).filter(
			func(button: Node) -> bool: return button.visible)  # "next level" is for campaign wins
	assert_eq(buttons.size(), 3)
	var main := _screen.get_edit_team_button()
	assert_eq(main.text, "Modifier l'équipe")
	assert_eq(main.theme_type_variation, &"PrimaryButton")
	assert_eq(_screen.get_replay_button().text, "Rejouer")
	assert_eq(_screen.get_home_button().text, "Accueil")
	for button: Button in [_screen.get_replay_button(), _screen.get_home_button()]:
		assert_eq(button.theme_type_variation, &"", button.text)


func test_pressing_edit_team_asks_for_placement_only() -> void:
	watch_signals(_screen)
	_screen.get_edit_team_button().pressed.emit()
	assert_signal_emit_count(_screen, "edit_team_requested", 1)
	assert_signal_not_emitted(_screen, "replay_requested")
	assert_signal_not_emitted(_screen, "home_requested")


func test_pressing_home_asks_for_home() -> void:
	watch_signals(_screen)
	_screen.get_home_button().pressed.emit()
	assert_signal_emit_count(_screen, "home_requested", 1)
	assert_signal_not_emitted(_screen, "replay_requested")


func test_main_button_is_at_the_bottom_center_and_targets_are_big() -> void:
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	_screen.reparent(frame, false)
	await wait_process_frames(2)
	var main := _screen.get_edit_team_button().get_global_rect()
	assert_almost_eq(main.get_center().x, 180.0, 1.0)
	assert_gt(main.get_center().y, 560.0)
	var above := [_screen.get_home_button(), _screen.get_replay_button()]
	var rects: Array = above.map(func(button: Button) -> Rect2: return button.get_global_rect())
	rects.append(main)
	for i in rects.size():
		assert_gte(rects[i].size.y, 48.0, "button %d" % i)
		if i > 0:
			assert_gte(rects[i].position.y - rects[i - 1].end.y, 8.0, "gap above button %d" % i)


func test_pressing_replay_asks_for_a_replay() -> void:
	watch_signals(_screen)
	_screen.get_replay_button().pressed.emit()
	assert_signal_emit_count(_screen, "replay_requested", 1)
