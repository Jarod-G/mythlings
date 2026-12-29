extends GutTest
## #878: the story scene as a small theatre.

const PANEL := preload("res://scenes/story/dialogue_panel.tscn")

var _panel: DialoguePanel
var _reduced: bool


func before_all() -> void:
	_reduced = Motion.is_reduced()


func before_each() -> void:
	Motion._reduced = false
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	frame.theme = load("res://ui/themes/main_theme.tres")
	add_child_autofree(frame)
	_panel = PANEL.instantiate()
	frame.add_child(_panel)
	await wait_process_frames(2)


func after_all() -> void:
	Motion._reduced = _reduced


func _line(key := "dialogue.welcome_1.text", speaker := "storyteller", answer := 0) -> Dictionary:
	return {"kind": "line", "speaker": speaker, "speaker_key": "speaker.storyteller.name",
			"text_key": key, "answer": answer, "scene": "a_before", "backdrop": "camp"}


func _stage_step(action: String, value := "", speaker := "") -> Dictionary:
	return {"kind": "stage", "speaker": speaker, "speaker_key": "", "text_key": "",
			"action": action, "value": value, "answer": 0, "scene": "a_before",
			"backdrop": "camp"}


func _choice(key: String) -> Dictionary:
	var step := _line(key)
	step["kind"] = "choice"
	return step


func test_directions_run_alone_and_the_button_ends_them() -> void:
	_panel.show_scene([_stage_step("enter", "right:slow", "ember_fox"), _line()])
	var stage := _panel.get_stage()
	assert_not_null(stage.get_actor("ember_fox"))
	assert_false(_panel.get_next_button().visible, "nothing to press while the fox walks")
	_panel.next()
	assert_eq(stage.get_actor("ember_fox").position, Vector2(280, StoryStage.GROUND_Y))
	assert_eq(_panel.get_line_text(), tr("dialogue.welcome_1.text"))
	assert_eq(_panel.get_next_button().text, "Suivant")


func test_a_silence_goes_on_by_itself() -> void:
	_panel.show_scene([_stage_step("silence", "0.1"), _line()])
	await wait_seconds(0.4)
	assert_true(_panel.get_next_button().visible)


func test_reduce_motion_cuts() -> void:
	Motion._reduced = true
	_panel.show_scene([_stage_step("enter", "left:jump", "ember_fox"),
			_stage_step("close_up", "", "ember_fox"), _stage_step("quake"), _line()])
	var fox := _panel.get_stage().get_actor("ember_fox")
	assert_eq(fox.position.x, 80.0)
	assert_eq(fox.scale.y, float(StoryStage.ACTOR_SCALE), "no zoom")
	assert_true(_panel.get_next_button().visible)


func test_the_fire_of_the_camp_changes_with_its_loop() -> void:
	_panel.show_scene([_line("ui.story.skip"), _stage_step("fire", "out"), _line()])
	assert_eq(AudioDirector.of(self).current_loop(), &"story_fire")
	_panel.next()
	_panel.next()
	assert_eq(_panel.get_stage().get_backdrop(), "camp_out")
	assert_eq(AudioDirector.of(self).current_loop(), &"")


func test_a_choice_answers_then_the_scene_goes_on() -> void:
	watch_signals(_panel)
	_panel.show_scene([_choice("ui.story.skip"), _choice("ui.story.next"),
			_line("dialogue.welcome_1.text", "storyteller", 1),
			_line("dialogue.welcome_2.text", "storyteller", 2),
			_line("dialogue.closing_1.text")])
	assert_false(_panel.get_next_button().visible)
	assert_eq(_panel.get_choice_buttons().size(), 2)
	(_panel.get_choice_buttons()[1] as Button).pressed.emit()
	assert_signal_emitted_with_parameters(_panel, "chosen", ["a_before", 2])
	assert_eq(_panel.get_line_text(), tr("dialogue.welcome_2.text"))
	_panel.next()
	_panel.next()
	assert_eq(_panel.get_line_text(), tr("dialogue.closing_1.text"), "both answers lead here")


func test_a_single_button_saves_nothing() -> void:
	watch_signals(_panel)
	_panel.show_scene([_choice("ui.story.next"), _line()])
	_panel.choose(1)
	assert_signal_not_emitted(_panel, "chosen")
	assert_eq(_panel.get_line_text(), tr("dialogue.welcome_1.text"))


func test_a_line_writes_itself_and_a_tap_shows_it_whole_first() -> void:
	_panel.show_scene([_line(), _line("dialogue.closing_1.text")])
	await wait_process_frames(2)
	assert_true(_panel.is_writing())
	assert_lt(_panel.get_line_label().visible_characters, 10)
	_panel.tap()
	assert_false(_panel.is_writing())
	assert_eq(_panel.get_line_label().visible_characters, -1)
	_panel.tap()
	assert_eq(_panel.get_line_text(), tr("dialogue.welcome_1.text"), "a double tap eats no line")
	await wait_seconds(DialoguePanel.TAP_GUARD + 0.1)
	_panel.tap()
	assert_eq(_panel.get_line_text(), tr("dialogue.closing_1.text"))


func test_a_tap_never_cuts_a_direction_and_no_old_text_stays() -> void:
	_panel.show_scene([_line(), _stage_step("enter", "right:slow", "ember_fox"),
			_line("dialogue.closing_1.text")])
	_panel.next()
	_panel.next()
	assert_false(_panel.get_line_label().is_visible_in_tree(), "the box is away while the fox walks")
	assert_eq(_panel.get_line_label().get_plain(), "")
	_panel.tap()
	assert_false(_panel.get_next_button().is_visible_in_tree(), "the fox still walks")


func test_two_answers_make_a_small_box() -> void:
	_panel.show_scene([_choice("ui.story.skip"), _choice("ui.story.next"), _line()])
	await wait_process_frames(3)
	var buttons := _panel.get_choice_buttons()
	assert_lt(_panel.get_node("%Panel").size.y, 150.0)
	for button: Button in buttons:
		assert_almost_eq(button.size.y, 48.0, 1.0)
		assert_lt(button.get_minimum_size().x, 330.0)


func test_every_answer_fits_its_button() -> void:
	var rows := DataLoader.new().load_table("dialogues")
	for id: String in rows:
		if rows[id]["kind"] == "choice":
			_panel.skip()
			_panel.show_scene([_choice("dialogue.%s.text" % id)])
			var button := _panel.get_choice_buttons()[0] as Button
			var width := button.get_theme_font("font").get_string_size(button.text,
					HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
			assert_lt(width, 300.0, id)


func test_the_boxes_of_a_long_line_end_on_a_mark() -> void:
	var rows := DataLoader.new().load_table("dialogues")
	for id: String in rows:
		if rows[id]["kind"] == "stage":
			continue
		var key := "dialogue.%s.text" % id
		_panel.skip()
		_panel.show_scene([_line(key)])
		var read := PackedStringArray()
		while _panel.visible:
			await wait_process_frames(1)
			var shown := _panel.get_line_label().get_plain()
			read.append(shown)
			assert_lt(_panel.get_line_label().get_line_count(), DialoguePanel.BOX_LINES + 1, id)
			assert_true(shown.rstrip("»\") ").right(1) in ".!?…,;:", "%s: %s" % [id, shown])
			_panel.next()
			_panel.next()
		assert_eq(" ".join(read), tr(key))
