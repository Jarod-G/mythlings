extends GutTest

var _notebook: Notebook


func before_each() -> void:
	var loader := DataLoader.new()
	_notebook = Notebook.load_from(loader)
	assert_eq(loader.errors.size(), 0, "the data loads")


func _reached(scenes: Array) -> Callable:
	return func(level_id: String, moment: String) -> bool:
		return Dialogues.scene_id(level_id, moment) in scenes


func _owns(ids: Array) -> Callable:
	return func(id: String) -> bool: return id in ids


func test_opens_at_the_end_of_chapter_1() -> void:
	assert_false(Notebook.is_open(0))
	assert_true(Notebook.is_open(1))


func test_questions_open_with_their_scene_and_close_with_another() -> void:
	assert_eq(_notebook.questions(_reached([])), [] as Array[Dictionary])
	var known := _notebook.questions(_reached(["dunes_01_before", "dunes_18_after"]))
	assert_eq(known.map(func(q: Dictionary) -> String: return q["id"]), ["torn_page", "mist_voice"])
	assert_false(known[0]["answered"])
	assert_eq(Notebook.last_answered(known), "")
	known = _notebook.questions(_reached(["dunes_01_before", "dunes_20_after"]))
	assert_true(known[0]["answered"])
	assert_eq(Notebook.last_answered(known), "torn_page")


func test_page_1_has_eight_lines_readable_once_the_chapter_is_done() -> void:
	var lines := _notebook.page_lines(_owns(["bennu_phoenix", "lerna_hydra"]), 0)
	assert_eq(lines.size(), 8)
	assert_true(lines[0]["owned"])
	assert_false(lines[0]["readable"], "blurred before the end of its chapter")
	lines = _notebook.page_lines(_owns(["bennu_phoenix", "lerna_hydra"]), 1)
	assert_true(lines[0]["readable"])
	assert_false(lines[1]["readable"], "not written yet")
	assert_false(lines[2]["owned"])


func test_every_change_has_its_own_news_id() -> void:
	var known := _notebook.questions(_reached(["dunes_01_before"]))
	var lines := _notebook.page_lines(_owns(["bennu_phoenix"]), 0)
	assert_eq(Array(Notebook.news_ids(known, lines)), ["torn_page:open", "bennu_phoenix:blurred"])
