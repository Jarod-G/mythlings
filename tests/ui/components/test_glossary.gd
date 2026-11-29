extends GutTest
## E10-6: every glossary term has a short French entry, shown by a button in a tooltip that fits
## the 360 px screen.

var _frame: Control


func before_each() -> void:
	_frame = Control.new()
	_frame.size = Vector2(360, 640)
	_frame.theme = load("res://ui/themes/main_theme.tres")
	add_child_autofree(_frame)


func after_each() -> void:
	InfoTooltip.close_open()


func test_the_terms_cover_the_game() -> void:
	for term: String in MonsterDef.ROLES + MonsterDef.LINEAGES + ["flame", "tide", "sylve",
			"rock", "storm", "frost", "hp", "atk", "def", "spd", "energy", "ultimate", "stars",
			"relics", "talents", "gold", "essences", "scales", "mist_shards",
			"awakening_shards", "fragments", "thread_of_fate", "hidden_links"]:
		assert_has(Glossary.TERMS, term)


func test_every_term_has_its_text_and_fits_the_screen() -> void:
	for term: String in Glossary.TERMS:
		var button := InfoButton.new(term)
		_frame.add_child(button)
		var tooltip := InfoTooltip.show_term(button, term)
		await wait_process_frames(2)
		assert_ne(tooltip.get_title_text(), Glossary.title_key(term), term)
		assert_ne(tooltip.get_body_text(), Glossary.text_key(term), term)
		assert_lte(tooltip.get_body_text().length(), 90, term)
		var panel := tooltip.get_panel().get_global_rect()
		assert_true(_frame.get_global_rect().encloses(panel), "%s %s" % [term, panel])
		button.queue_free()


func test_a_button_opens_one_tooltip_that_closes() -> void:
	var row := GlossaryRow.new()
	_frame.add_child(row)
	row.show_terms(["flame", "gold", "flame", "nothing"])
	assert_eq(row.get_terms(), ["flame", "gold"])
	var button := row.get_button("gold")
	assert_eq(button.text, tr(Glossary.title_key("gold")))
	assert_gte(button.custom_minimum_size.y, 48.0)
	row.get_button("flame").pressed.emit()
	button.pressed.emit()
	assert_eq(_frame.find_children("*", "InfoTooltip", false, false).size(), 1)
	assert_true(InfoTooltip.close_open())
	assert_false(InfoTooltip.close_open())


func test_the_screens_show_their_terms() -> void:
	var state := PlayerState.new_game(0)
	StarterTeam.load_from(DataLoader.new()).grant(state, 0)
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	var team: TeamScreen = load("res://scenes/team/team_screen.tscn").instantiate()
	_frame.add_child(team)
	team.setup(DataLoader.new())
	team.show_state(state)
	for term: String in ["flame", "guardian", "hidden_links"]:
		assert_has(team.get_glossary().get_terms(), term)
	var sheet: MonsterSheet = load("res://scenes/grimoire/monster_sheet.tscn").instantiate()
	_frame.add_child(sheet)
	sheet.setup(DataLoader.new())
	sheet.show_monster(catalog.get_def("ember_fox"), state)
	for term: String in ["flame", "blade", "totem_beast", "thread_of_fate"]:
		assert_has(sheet.get_glossary().get_terms(), term)
	var screen: MonsterScreen = load("res://scenes/monster/monster_screen.tscn").instantiate()
	_frame.add_child(screen)
	assert_has(screen.get_glossary().get_terms(), "essences")
