extends GutTest
## E10-9: the book from Home, Settings and the "?" of each screen.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 12
	data["campaign"]["stars"] = {"dunes_20": 1}
	data["monsters"]["ember_fox"] = {"level": 1, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_home_opens_the_list_and_back_goes_up_one_step() -> void:
	_main.get_home().get_book_button().pressed.emit()
	var book: BookScreen = _main.get_book()
	assert_true(book.visible)
	assert_eq(book.get_chapter(), "")
	book.get_chapter_button("fight").pressed.emit()
	assert_eq(book.get_chapter(), "fight")
	_back()
	assert_true(book.visible)
	assert_eq(book.get_chapter(), "")
	_back()
	assert_false(book.visible)
	assert_true(_main.is_home_shown())


func test_the_settings_no_longer_carry_a_book_entry() -> void:
	var home: HomeScreen = _main.get_home()
	home.get_settings_button().pressed.emit()
	assert_true(home.is_settings_open())
	var titles := home.find_children("*", "Button", true, false).filter(
			func(button: Button) -> bool: return button.is_visible_in_tree()).map(
			func(button: Button) -> String: return button.text)
	assert_does_not_have(titles, tr("ui.book.title"), "the Book is on the side menu only")
	home.get_book_button().pressed.emit()
	assert_true(_main.get_book().visible, "the side button still opens it")


func test_arrows_and_swipes_turn_the_pages() -> void:
	_main.show_book("fight")
	var book: BookScreen = _main.get_book()
	await wait_process_frames(2)
	assert_string_starts_with(book.get_indicator_text(), "Page 1 sur")
	assert_true(book.get_previous_button().disabled)
	book.get_next_button().pressed.emit()
	assert_string_starts_with(book.get_indicator_text(), "Page 2 sur")
	assert_string_contains(book.get_page_text(), "100")
	for entry: Array in [[true, 200.0], [false, 60.0]]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = entry[0]
		event.position = Vector2(entry[1], 100)
		book.get_page_area().gui_input.emit(event)
	assert_string_starts_with(book.get_indicator_text(), "Page 3 sur")


func test_the_question_mark_of_each_screen_opens_its_chapter() -> void:
	assert_false(_main.get_help_button().visible, "Home has the book button")
	var screens := {"grimoire": "captures", "well": "well", "echo": "echo",
			"titan": "titan", "campaign": "campaign", "quests": "quests", "events": "events",
			"shop": "market"}
	for screen: String in screens:
		if screen == "campaign":
			_main.show_campaign()
		elif screen == "quests":
			_main.show_dailies()
		else:
			_main.show_tab(screen)
		await wait_process_frames(2)
		var help: Button = _main.get_help_button()
		assert_true(help.visible, screen)
		help.pressed.emit()
		var book: BookScreen = _main.get_book()
		assert_eq(book.get_chapter(), screens[screen], screen)
		_back()
		assert_false(book.visible, "back returns to the screen")


func test_no_question_mark_over_a_monster_sheet() -> void:
	_main.show_tab("grimoire")
	_main.get_grimoire().open_sheet("ember_fox")
	await wait_process_frames(2)
	assert_false(_main.get_help_button().visible)


func test_a_locked_chapter_tells_its_condition() -> void:
	_main.show_book("echo")
	assert_false(_main.get_book().get_page_text().begins_with("book."))
	_main.player.add_currency("gold", 1, NOW)
	assert_string_ends_with(_main.get_book().get_indicator_text(), "sur 2")


func test_it_fits_the_screen() -> void:
	_main.show_book("lineages")
	await wait_process_frames(3)
	var book: BookScreen = _main.get_book()
	var area := Rect2(_main.global_position, Vector2(360, 640))
	for button: Button in [book.get_previous_button(), book.get_next_button(),
			book.get_back_button()]:
		assert_true(area.encloses(button.get_global_rect()))
		assert_gte(button.get_global_rect().size.y, 48.0)


func test_the_elements_chapter_opens_on_the_triangles() -> void:
	_main.show_book("elements")
	var book: BookScreen = _main.get_book()
	await wait_process_frames(2)
	assert_true(book.get_chart().visible)
	assert_true(book.get_page_area().get_global_rect().encloses(book.get_chart().get_global_rect()))
	book.get_next_button().pressed.emit()
	assert_false(book.get_chart().visible)


## E12-9: the "Histoire" entry lists the scenes read; one tap reads it again over the book.
func test_the_story_scenes_read_can_be_read_again() -> void:
	_main.story_seen = StorySeen.new()
	_main.show_book()
	var book: BookScreen = _main.get_book()
	assert_false(book.get_story_button().visible, "nothing read yet")
	_back()
	_main.story_seen.mark_seen("dunes_01", "chapter_intro")
	_main.story_seen.mark_seen("dunes_01", "before")
	_main.story_seen.mark_seen("dunes_05", "after")
	_main.show_book()
	assert_true(book.get_story_button().visible)
	book.get_story_button().pressed.emit()
	assert_true(book.is_showing_stories())
	var entries := book.get_story_entries()
	assert_eq(entries.size(), 2)
	assert_eq((entries[0] as Button).text, tr("ui.book.story_chapter_intro"), "named by its first moment")
	assert_eq((entries[1] as Button).text, tr("dialogue.dunes_05_after.title"))
	var headers := book.get_story_headers()
	assert_eq(headers.size(), 1)
	assert_eq((headers[0] as SectionHeader).get_title(),
			tr("ui.book.story_chapter") % [1, tr("region.amber_dunes.name")])
	(entries[1] as Button).pressed.emit()
	var panel: DialoguePanel = _main.get_dialogue()
	assert_true(panel.visible)
	while not panel.get_next_button().visible:
		panel.next()
	assert_eq(panel.get_line_text(), tr("dialogue.dunes_05_after_3.text"))
	_back()
	assert_false(panel.visible, "back closes the scene first")
	assert_true(book.is_showing_stories())
	_back()
	assert_eq(book.get_chapter(), "")
	assert_false(book.is_showing_stories())


## #774: the 18 chapters sit in four groups of tiles, each large enough to touch.
func test_every_chapter_has_one_tile_in_a_group() -> void:
	var grouped: Array = []
	for group: Array in BookScreen.GROUPS.values():
		grouped.append_array(group)
	grouped.sort()
	var chapters := StorytellerBook.CHAPTERS.duplicate()
	chapters.sort()
	assert_eq(grouped, Array(chapters))
	_main.show_book()
	await wait_process_frames(2)
	for chapter in StorytellerBook.CHAPTERS:
		var size: Vector2 = _main.get_book().get_chapter_button(chapter).size
		assert_gte(size.x, 44.0, chapter)
		assert_gte(size.y, 44.0, chapter)


func test_every_page_fits_and_has_its_picture() -> void:
	_main.show_book("placement")
	var book: BookScreen = _main.get_book()
	var area := Rect2(_main.global_position, Vector2(360, 640))
	for chapter in StorytellerBook.CHAPTERS:
		_main.show_book(chapter)
		await wait_process_frames(2)
		assert_true(area.encloses(book.get_page_area().get_global_rect()), chapter)
		assert_true(area.encloses(book.get_next_button().get_global_rect()), chapter)
	_main.show_book("placement")
	assert_eq(book.get_picture().get_monster_count(), 3)


func test_every_page_of_text_has_a_title() -> void:
	var rules := StorytellerBook.load_from(DataLoader.new())
	for chapter in StorytellerBook.CHAPTERS:
		for page: Dictionary in rules.pages(chapter, _main.player):
			if page.has("key"):
				var key := BookScreen.title_key(page["key"])
				assert_ne(tr(key), key, "missing %s" % key)
