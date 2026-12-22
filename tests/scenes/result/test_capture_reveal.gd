extends GutTest
## E10-57: a new capture is revealed before the summary.

var _reveal: CaptureReveal


func before_each() -> void:
	Motion.set_reduced(false)
	_reveal = CaptureReveal.new()
	add_child_autofree(_reveal)
	await wait_process_frames(2)


func after_all() -> void:
	Motion.set_reduced(false)


func _new(id: String) -> Dictionary:
	return {"kind": "capture", "monster_id": id, "new": true, "fragments": 0}


func _duplicate(id: String) -> Dictionary:
	return {"kind": "capture", "monster_id": id, "new": false, "fragments": 5}


func test_only_new_captures_are_revealed() -> void:
	assert_eq(CaptureReveal.count_new([_new("ember_fox"), _duplicate("tide_sprite"),
			{"kind": "thread", "monster_id": "moss_toad"}]), 1)
	watch_signals(_reveal)
	assert_false(_reveal.play([_duplicate("ember_fox")]), "a duplicate is no moment")
	assert_false(_reveal.visible)
	assert_signal_not_emitted(_reveal, "finished")


func test_a_new_capture_starts_as_a_silhouette_then_shows_the_monster() -> void:
	assert_true(_reveal.play([_new("ember_fox")]))
	assert_true(_reveal.visible)
	assert_true(_reveal.get_portrait().is_silhouette())
	assert_false(_reveal.is_done())
	assert_true(_reveal.get_next_button().disabled)
	await wait_until(func() -> bool: return _reveal.is_done(), 4.0)
	assert_false(_reveal.get_portrait().is_silhouette())
	assert_eq(_reveal.get_name_text(), "Renard de Braise")
	assert_eq(_reveal.get_rarity_text(), tr("rarity.%s.name" % "common"))


func test_a_tap_skips_to_the_end_but_not_past_the_next_button() -> void:
	watch_signals(_reveal)
	_reveal.play([_new("ember_fox")])
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	_reveal._on_input(tap)
	assert_true(_reveal.is_done())
	assert_false(_reveal.get_portrait().is_silhouette())
	assert_signal_not_emitted(_reveal, "finished", "Suivant still has to be pressed")
	assert_true(_reveal.visible)


func test_several_captures_play_in_a_row_then_finish() -> void:
	watch_signals(_reveal)
	_reveal.play([_new("ember_fox"), _duplicate("tide_sprite"), _new("moss_toad")])
	assert_eq(_reveal.get_index_shown(), 0)
	_reveal.skip()
	_reveal.get_next_button().pressed.emit()
	assert_eq(_reveal.get_index_shown(), 1, "the duplicate is skipped, the second new one follows")
	assert_true(_reveal.get_portrait().is_silhouette())
	_reveal.skip()
	assert_signal_not_emitted(_reveal, "finished")
	_reveal.get_next_button().pressed.emit()
	assert_signal_emitted(_reveal, "finished")
	assert_false(_reveal.visible)


func test_reduced_motion_is_a_plain_fade_without_a_silhouette() -> void:
	Motion.set_reduced(true)
	_reveal.play([_new("ember_fox")])
	assert_false(_reveal.get_portrait().is_silhouette())
	await wait_until(func() -> bool: return _reveal.is_done(), 3.0)
	assert_false(_reveal.get_next_button().disabled)


func test_the_cry_follows_the_sound_setting_and_each_monster_has_its_pitch() -> void:
	var audio := AudioDirector.of(_reveal)
	await wait_process_frames(2)
	audio.set_sound(true)
	await wait_seconds(1.0)  # the cry of an earlier reveal is over
	watch_signals(audio)
	_reveal.play([_new("ember_fox")])
	_reveal.skip()
	assert_signal_emitted_with_parameters(audio, "cry_played", ["ember_fox"])
	assert_eq(AudioCues.pitch_of("ember_fox"), AudioCues.pitch_of("ember_fox"))
	assert_ne(AudioCues.pitch_of("ember_fox"), AudioCues.pitch_of("tide_sprite"))
	for id in ["ember_fox", "tide_sprite", "moss_toad", "kyubi_kitsune"]:
		assert_between(AudioCues.pitch_of(id), 0.85, 1.35, id)


func test_the_result_screen_reveals_before_the_summary() -> void:
	var result: ResultScreen = load("res://scenes/result/result_screen.tscn").instantiate()
	add_child_autofree(result)
	await wait_process_frames(2)
	result.hide()  # the fight screen keeps it hidden until the replay ends
	result.set_rewards([_new("ember_fox")])
	result.show_result({"type": "end", "winner": "player"})
	assert_true(result.get_reveal().visible)
	result.get_reveal().skip()
	result.get_reveal().get_next_button().pressed.emit()
	assert_false(result.get_reveal().visible)
	var plain: ResultScreen = load("res://scenes/result/result_screen.tscn").instantiate()
	add_child_autofree(plain)
	await wait_process_frames(2)
	plain.hide()
	plain.set_rewards([_duplicate("ember_fox")])
	plain.show_result({"type": "end", "winner": "player"})
	assert_false(plain.get_reveal().visible, "no reveal without a new monster")


func test_a_skip_stops_the_wobble_and_no_flash_covers_the_screen() -> void:
	_reveal.play([_new("ember_fox")])
	await wait_process_frames(2)
	_reveal.skip()
	assert_eq(_reveal.get_portrait().rotation, 0.0)
	await wait_process_frames(10)
	assert_eq(_reveal.get_portrait().rotation, 0.0, "still straight")
	for child in _reveal.get_children():
		assert_false(child is ColorRect, "no full-screen flash")


func test_revoir_does_not_play_the_reveal_again() -> void:
	var result: ResultScreen = load("res://scenes/result/result_screen.tscn").instantiate()
	add_child_autofree(result)
	await wait_process_frames(2)
	result.hide()
	result.set_rewards([_new("ember_fox")])
	result.show_result({"type": "end", "winner": "player"})
	result.get_reveal().skip()
	result.get_reveal().get_next_button().pressed.emit()
	result.hide()
	result.show_result({"type": "end", "winner": "player"})
	assert_false(result.get_reveal().visible, "shown once per fight")
