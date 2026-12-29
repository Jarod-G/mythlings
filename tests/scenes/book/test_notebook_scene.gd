extends GutTest
## #880: "Ce que je sais" in the game: the card of the Book, the "!" of the camp and the summary.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control


func _open(chapter_done: bool, left_at := 0) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["expeditions"]["last_collected_at"] = NOW
	var levels := DataLoader.new().load_table("campaign_levels")
	for level_id: String in levels:
		if chapter_done and levels[level_id]["region"] == "amber_dunes":
			data["campaign"]["stars"][level_id] = 1
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.last_seen.at = left_at
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func test_hidden_before_the_end_of_chapter_1() -> void:
	await _open(false)
	_main.show_book()
	assert_false(_main.get_book().get_notebook_button().visible)
	assert_false(_main.get_node("%Home").get_book_badge().visible)


func test_the_mark_leaves_once_the_notebook_is_read() -> void:
	await _open(true)
	var home: HomeScreen = _main.get_node("%Home")
	assert_true(home.get_book_badge().visible)
	_main.show_book()
	var book: BookScreen = _main.get_book()
	assert_true(book.get_notebook_badge().visible)
	book.get_notebook_button().pressed.emit()
	assert_true(book.is_showing_notebook())
	assert_false(home.get_book_badge().visible)
	var texts := book.get_notebook().get_texts()
	assert_has(texts, tr("question.torn_page.answer"))
	assert_eq(book.get_notebook().get_blurred_lines().size(), 0, "no legendary owned")
	book.go_back()
	assert_false(book.is_showing_notebook())
	assert_true(book.visible)


func test_the_scene_after_a_week_away_starts_with_a_summary() -> void:
	await _open(true, NOW - 8 * 86400)
	_main._play_story("dunes_01", Dialogues.BEFORE_LEVEL)
	assert_eq(_main.get_dialogue().get_line_text(), tr("question.torn_page.recap"))
	assert_false(_main.story_seen.is_seen("recap", "due"))


func test_no_summary_after_a_short_break() -> void:
	await _open(true, NOW - 6 * 86400)
	assert_false(_main.story_seen.is_seen("recap", "due"))
