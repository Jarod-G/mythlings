extends GutTest
## E10-22: skill cards on the monster sheet, the team panel and the Book.

const NOW := 1796083200

var _frame: Control
var _info: SkillInfo


func before_all() -> void:
	_info = SkillInfo.load_from(DataLoader.new())


func before_each() -> void:
	_frame = Control.new()
	_frame.size = Vector2(360, 640)
	add_child_autofree(_frame)


func after_each() -> void:
	InfoTooltip.close_open()


func _card(skill_id: String, compact := false) -> SkillCard:
	var card := SkillCard.new()
	_frame.add_child(card)
	card.show_skill(skill_id, _info.describe(skill_id), compact)
	return card


func test_a_card_shows_name_line_and_numbers() -> void:
	var card := _card("ember_fox_ultimate")
	assert_eq(card.get_name_text(), "Vague de braises")
	assert_eq(card.get_line_text(), "Blesse une ligne ennemie.")
	assert_eq(card.get_chip_texts(),
			PackedStringArray(["Dégâts 150 %", "Ennemis · ligne", "Énergie 100"]))
	assert_true(card.is_glowing(), "an ultimate glows")
	assert_false(_card("ember_fox_passive").is_glowing())


func test_a_compact_card_is_a_name_only() -> void:
	var card := _card("ember_fox_ultimate", true)
	assert_eq(card.get_line_text(), "")
	assert_eq(card.get_chip_texts().size(), 0)


func test_a_tap_tells_everything() -> void:
	var tooltip := _card("moss_toad_ultimate", true).tap()
	assert_string_contains(tooltip.get_body_text(), "étourdit")
	assert_string_contains(tooltip.get_body_text(), "Étourdit 2 s")


func test_every_monster_renders_its_cards_without_overflow() -> void:
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	var sheet: MonsterSheet = load("res://scenes/grimoire/monster_sheet.tscn").instantiate()
	_frame.add_child(sheet)
	sheet.setup(DataLoader.new())
	var data := PlayerState.new_game(NOW).to_dict()
	for id in catalog.ids():
		data["monsters"][id] = {"level": 1, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	var state := PlayerState.from_dict(data)
	for id in catalog.ids():
		sheet.show_monster(catalog.get_def(id), state)
		await wait_process_frames(2)
		var cards := sheet.get_skill_cards()
		assert_eq(cards.size(), 2, id)
		for card: SkillCard in cards:
			assert_false(card.get_name_text().begins_with("skill."), id)
			for text in card.get_chip_texts():
				assert_false(text.contains("ui.skill"), text)
			assert_lte(card.get_global_rect().end.x,
					_frame.get_global_rect().end.x, id)


func test_the_book_has_a_skills_chapter_with_cards() -> void:
	var book: BookScreen = load("res://scenes/book/book_screen.tscn").instantiate()
	_frame.add_child(book)
	book.setup(DataLoader.new())
	book.open(PlayerState.new_game(NOW), 0, "skills")
	assert_eq(book.get_skill_card().get_name_text(), "Passif")
	book.turn(1)
	assert_eq(book.get_skill_card().get_name_text(), "Ultime")
	assert_true(book.get_skill_card().is_glowing())
	book.turn(1)
	assert_eq(book.get_skill_card().get_name_text(), "Attaque")
