extends GutTest
## E10-9: the chapters of the Storyteller's Book, their texts, numbers and locks.

const NOW := 1796083200

var _book: StorytellerBook


func before_all() -> void:
	_book = StorytellerBook.load_from(DataLoader.new())


## A player of `rank` with every chapter of the campaign won, owning `owned`.
func _state(rank := 60, chapters := true, owned: Array = []) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	if chapters:
		data["campaign"]["stars"] = {"dunes_20": 1, "archipelago_20": 1}
	for id: String in owned:
		data["monsters"][id] = {"level": 1, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	return PlayerState.from_dict(data)


func test_every_chapter_and_page_has_its_texts() -> void:
	var state := _state()
	for chapter in StorytellerBook.CHAPTERS:
		_assert_text("book.%s.title" % chapter, [])
		var pages := _book.pages(chapter, state)
		assert_gt(pages.size(), 0, chapter)
		for page in pages:
			if page.has("key"):
				_assert_text(page["key"], page["args"])
			elif page.has("skill"):
				_assert_text("ui.skill.%s.about" % page["skill"], [])
			else:
				assert_has(Glossary.TERMS, page["term"])
				_assert_text(Glossary.text_key(page["term"]), [])


## The key exists and its placeholders take exactly the numbers given.
func _assert_text(key: String, args: Array) -> void:
	var text := tr(key)
	assert_ne(text, key, "missing %s" % key)
	var marks := RegEx.create_from_string("%d").search_all(text).size()
	assert_eq(marks, args.size(), key)


func test_numbers_come_from_the_data() -> void:
	var state := _state()
	assert_eq(_book.pages("fight", state)[1]["args"], [25, 10, 100])
	assert_eq(_book.pages("elements", state)[0]["args"], [25, 20])
	assert_eq(_book.pages("progression", state)[4]["args"], [10, 25, 40])
	assert_eq(_book.pages("captures", state)[1]["args"], [30, 75, 200, 600])


func test_a_locked_mode_shows_its_condition_only() -> void:
	var state := _state(1, false)
	for chapter: String in ["well", "echo", "titan", "quests"]:
		assert_true(_book.is_locked(chapter, state), chapter)
		assert_eq(_book.pages(chapter, state), [{"locked_mode": chapter}] as Array[Dictionary])
	for chapter: String in ["campaign", "expeditions", "goal"]:
		assert_false(_book.is_locked(chapter, state), chapter)


func test_only_found_links_are_told() -> void:
	var links := func(state: PlayerState) -> Array:
		return _book.pages("lineages", state).filter(
				func(page: Dictionary) -> bool: return page.has("link"))
	assert_eq(links.call(_state(1, false, ["sun_cobra"])), [])
	assert_eq(links.call(_state(1, false, ["sun_cobra", "bennu_phoenix"])),
			[{"link": "solar_court"}])


func test_an_unknown_chapter_has_no_page() -> void:
	assert_eq(_book.pages("nowhere", _state()).size(), 0)
