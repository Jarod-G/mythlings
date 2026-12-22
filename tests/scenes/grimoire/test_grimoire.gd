extends GutTest
## E7-3: grid of every monster, silhouettes, monster sheet, Thread of Fate, long press, rounded
## numbers.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _grimoire: GrimoireScreen
var _quits := 0


func before_each() -> void:
	_quits = 0
	var data := PlayerState.new_game(NOW).to_dict()
	data["monsters"]["ember_fox"] = {"level": 11, "stars": 1,
			"relics": [null, null], "talents": [null, null, null], "obtained_at": NOW}
	data["thread_of_fate"] = {"tide_sprite": 21}
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.quit_app = func() -> void: _quits += 1
	# Without it, time past NOW opens the expedition gains over the Grimoire.
	_main.clock = func() -> int: return NOW
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	_main.get_nav_bar().get_tab_button("grimoire").pressed.emit()
	_grimoire = _main.get_grimoire()
	_grimoire.filter_by("", GrimoireScreen.TAB_ALL)
	await wait_process_frames(3)


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _open(id: String) -> MonsterSheet:
	_grimoire.get_cell(id).pressed.emit()
	await wait_process_frames(2)
	return _grimoire.get_sheet()


func test_the_tab_shows_every_monster() -> void:
	assert_true(_grimoire.visible)
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	assert_eq(_grimoire.get_cell_ids().size(), catalog.ids().size())
	for id in catalog.ids():
		assert_not_null(_grimoire.get_cell(id), id)
	assert_eq(_grimoire.get_count_text(), "2 / %d" % catalog.ids().size())
	assert_eq(_grimoire.get_tab_chips().get_chip(GrimoireScreen.TAB_OWNED).text, "Capturés · 1")
	assert_eq(_grimoire.get_tab_chips().get_chip(GrimoireScreen.TAB_ALL).text,
			"Tous · %d" % catalog.ids().size())


func test_only_monsters_not_owned_are_silhouettes() -> void:
	for id: String in _grimoire.get_cell_ids():
		var portrait: MonsterPortrait = _grimoire.get_cell(id).get_meta(&"portrait")
		assert_eq(portrait.is_silhouette(), id != "ember_fox", id)


func test_a_silhouette_of_a_sprite_is_flat_grey() -> void:
	var image := Image.create(2, 1, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 0, Color.RED)
	image.set_pixel(1, 0, Color(0, 0, 0, 0))
	var grey := MonsterPortrait.silhouette_of(ImageTexture.create_from_image(image)).get_image()
	assert_eq(grey.get_pixel(0, 0).to_html(), MonsterPortrait.SILHOUETTE.to_html())
	assert_eq(grey.get_pixel(1, 0).a, 0.0)


func test_the_sheet_of_an_owned_monster() -> void:
	var sheet: MonsterSheet = await _open("ember_fox")
	assert_true(_grimoire.is_sheet_open())
	assert_eq(sheet.get_name_text(), "Renard de Braise")
	assert_eq(sheet.get_element_badge().element_id, "flame")
	assert_eq(sheet.get_portrait().custom_minimum_size, MonsterPortrait.LARGE)
	assert_true(sheet.get_element_badge().visible, "a sprite does not say the element")
	assert_eq(sheet.get_traits_text(), "Flamme · Commun\nBêtes Totems · Lame")
	# Level 11 = +50 %, 1 star = +5 % on HP, ATK and DEF; SPD never grows with them.
	assert_eq(sheet.get_stats_text(), "PV 4725\nATQ 394\nDÉF 189\nVIT 105")
	assert_string_starts_with(sheet.get_progress_text(), "Niveau 11 · Éveil 1/5 · Puissance : ")
	assert_eq(sheet.get_lit_stars(), 1, "the awakening shows as stars")
	assert_true(sheet.is_section_shown("skills"))
	assert_eq(sheet.get_skill_cards()[0].get_name_text(), "Pelage ardent")
	assert_has(sheet.get_skill_cards()[1].get_chip_texts(), "Énergie 100")
	assert_string_starts_with(sheet.get_recap_text(), "Fort contre : Sylve\nFaible contre : Marée")
	assert_string_contains(sheet.get_section_text("sources"), "Dunes d'Ambre : niveaux")
	assert_false(sheet.is_section_shown("links"), "no partner owned")
	assert_eq(sheet.get_subtitle_text(), "Un renard dont la queue garde la chaleur des vieux contes.")
	assert_eq(sheet.get_story_text(), tr("monster.ember_fox.grimoire"))
	assert_string_starts_with(sheet.get_story_text(), "Les anciens")
	assert_false(sheet.get_portrait().is_silhouette())


func test_a_monster_not_owned_keeps_its_secrets_but_shows_its_thread() -> void:
	var sheet: MonsterSheet = await _open("tide_sprite")
	assert_eq(sheet.get_name_text(), "Ondine des Marées")
	assert_eq(sheet.get_traits_text(), "Marée · Rare\nSylphes · Soutien")
	assert_eq(sheet.get_stats_text(), "Rencontré, pas encore capturé.")
	for section: String in MonsterSheet.OWNED_ONLY:
		assert_false(sheet.is_section_shown(section), section)
	assert_true(sheet.get_portrait().is_silhouette())
	assert_true(sheet.get_element_badge().visible, "its element still shows")
	assert_eq(sheet.get_thread_text(), "Fil du Destin : 21 / 75")
	assert_eq(sheet.get_thread_hint_text(), "", "the thread says it all")


func test_every_monster_has_a_page() -> void:
	for id: String in _grimoire.get_cell_ids():
		_grimoire.open_sheet(id)
		var sheet := _grimoire.get_sheet()
		assert_false(sheet.get_name_text().begins_with("monster."), id)
		assert_string_starts_with(sheet.get_thread_text(), "Fil du Destin : ")


func test_legendaries_say_where_they_are_found() -> void:
	var rows := DataLoader.new().load_table("monsters")
	for id: String in rows:
		if rows[id]["rarity"] == "legendary":
			var sheet: MonsterSheet = await _open(id)
			assert_string_contains(sheet.get_thread_hint_text(), "Gardiens")
			return
	fail_test("no legendary monster in the data")


func test_a_monster_never_met_has_no_name() -> void:
	var sheet: MonsterSheet = await _open("granite_ram")
	assert_eq(sheet.get_name_text(), "???")
	assert_eq(_grimoire.get_cell("granite_ram").get_meta(&"label").text, "???")
	assert_eq(_grimoire.get_cell("tide_sprite").get_meta(&"label").text, "Ondine des Marées")


func test_it_opens_on_the_captured_monsters() -> void:
	_grimoire.get_tab_chips().get_chip(GrimoireScreen.TAB_OWNED).pressed.emit()
	assert_eq(_grimoire.get_shown_ids(), ["ember_fox"])
	assert_false(_grimoire.get_regions_button().visible)
	_grimoire.get_tab_chips().get_chip(GrimoireScreen.TAB_ALL).pressed.emit()
	assert_gt(_grimoire.get_shown_ids().size(), 1)
	assert_true(_grimoire.get_regions_button().visible)


func test_filters_by_element_and_tab() -> void:
	_grimoire.filter_by("flame", GrimoireScreen.TAB_ALL)
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	for id: String in _grimoire.get_shown_ids():
		assert_eq(catalog.get_def(id).element, "flame", id)
	_grimoire.filter_by("flame", GrimoireScreen.TAB_OWNED)
	assert_eq(_grimoire.get_shown_ids(), ["ember_fox"])
	assert_string_contains(_grimoire.get_regions_text(), "Archipel Profond 0 %")


## E11-4: filters that match nothing say so and offer to show everything again.
func test_filters_with_no_match_show_the_empty_state() -> void:
	var empty := _grimoire.get_empty_state()
	assert_false(empty.visible)
	_grimoire.filter_by("rock", GrimoireScreen.TAB_OWNED)
	assert_eq(_grimoire.get_shown_ids(), [])
	assert_true(empty.is_visible_in_tree())
	empty.get_button().pressed.emit()
	assert_false(empty.visible)
	assert_gt(_grimoire.get_shown_ids().size(), 1)


## E10-67: the story tab is cards that fold; an owned monster opens on its tale.
func test_the_story_cards_fold() -> void:
	var sheet: MonsterSheet = await _open("ember_fox")
	assert_true(sheet.is_section_open("lore"))
	assert_false(sheet.is_section_open("sources"))
	sheet.get_section_button("sources").button_pressed = true
	assert_true(sheet.is_section_open("sources"))
	sheet.get_section_button("lore").button_pressed = false
	assert_false(sheet.is_section_open("lore"))
	assert_gte(sheet.get_section_button("lore").custom_minimum_size.y, 48.0)
	sheet.hide()
	sheet = await _open("tide_sprite")
	assert_true(sheet.is_section_open("sources"), "not owned: where to capture it")


func test_numbers_are_rounded() -> void:
	var cases := {0: "0", 950: "950", 9999: "9999", 10000: "10k", 12449: "12.4k",
			999940: "999.9k", 999960: "1M", 2500000: "2.5M", -12400: "-12.4k"}
	for value: int in cases:
		assert_eq(NumberFormat.compact(value), cases[value], str(value))


func test_back_closes_the_sheet_then_returns_home() -> void:
	await _open("ember_fox")
	_back()
	assert_false(_grimoire.is_sheet_open())
	assert_true(_grimoire.visible)
	_back()
	assert_true(_main.is_home_shown())
	assert_false(_grimoire.visible)
	assert_eq(_quits, 0)


func test_it_leaves_with_the_tab() -> void:
	_main.show_tab("storyteller")
	assert_false(_grimoire.visible)


func test_targets_fit_the_screen_above_the_navigation_bar() -> void:
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	var nav: Rect2 = _main.get_nav_bar().get_global_rect()
	for id: String in _grimoire.get_cell_ids().slice(0, GrimoireScreen.COLUMNS):
		var rect := _grimoire.get_cell(id).get_global_rect()
		assert_gte(rect.size.x, 48.0, id)
		assert_gte(rect.size.y, 48.0, id)
		assert_gte(rect.position.x, screen.position.x, id)
		assert_lte(rect.end.x, screen.end.x, id)
	var sheet: MonsterSheet = await _open("ember_fox")
	var close := sheet.get_close_button().get_global_rect()
	assert_true(screen.encloses(close))
	assert_lte(close.end.y, nav.position.y)
	assert_lt(close.get_center().x, screen.get_center().x, "back at the top left")
	for button: Button in [sheet.get_tab_button("stats"), sheet.get_info_button(),
			sheet.get_previous_button(), sheet.get_next_button()]:
		assert_gte(button.get_global_rect().size.y, 48.0)
		assert_lte(button.get_global_rect().end.x, screen.end.x)


## A word wider than its cell would be split in two lines.
func test_no_monster_name_is_split_inside_a_word() -> void:
	var theme: Theme = load("res://ui/themes/main_theme.tres")
	var font := theme.default_font
	var size := theme.get_font_size("font_size", "SmallLabel")
	var room := GrimoireScreen.CELL_SIZE.x - 2.0 * GrimoireScreen.CELL_MARGIN
	for id: String in MonsterCatalog.load_from(DataLoader.new()).ids():
		for word: String in tr("monster.%s.name" % id).split(" "):
			assert_lte(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, room, word)


func test_region_completion_waits_behind_its_button() -> void:
	assert_false(_grimoire.is_completion_shown())
	_grimoire.get_regions_button().button_pressed = true
	assert_true(_grimoire.is_completion_shown())


func test_a_tap_on_a_stat_tells_what_it_means() -> void:
	var sheet: MonsterSheet = await _open("ember_fox")
	sheet.get_stat_button("atk").pressed.emit()
	assert_true(InfoTooltip.is_open())
	InfoTooltip.close_open()


func test_the_header_fits_the_screen() -> void:
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	var button := _grimoire.get_regions_button().get_global_rect()
	assert_true(screen.encloses(button))
	assert_gte(button.size.y, 48.0)


func test_a_met_monster_says_where_to_capture_it() -> void:
	var data := PlayerState.new_game(0).to_dict()
	data["thread_of_fate"] = {"moss_toad": 3, "lantern_wisp": 1}
	var grimoire: GrimoireScreen = load("res://scenes/grimoire/grimoire_screen.tscn").instantiate()
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	frame.theme = load("res://ui/themes/main_theme.tres")
	add_child_autofree(frame)
	frame.add_child(grimoire)
	grimoire.setup(DataLoader.new())
	grimoire.show_state(PlayerState.from_dict(data))
	assert_eq(grimoire.get_cell_source_text("moss_toad"), "Dunes 1")
	assert_eq(grimoire.get_cell_source_text("ember_fox"), "", "unknown")
	grimoire.open_sheet("moss_toad")
	assert_string_contains(grimoire.get_sheet().get_section_text("stats"), "Rencontré")
	grimoire.close_sheet()
	await wait_process_frames(3)
	var cell := grimoire.get_cell("lantern_wisp")
	var source: Label = cell.get_meta(&"source")
	assert_true(cell.get_global_rect().encloses(source.get_global_rect()), "under a long name")


func test_the_recap_lights_the_element_of_the_monster() -> void:
	var sheet := await _open("ember_fox")
	assert_eq(sheet.get_chart().get_triangle(0).get_highlighted(), "flame")
	assert_eq(sheet.get_chart().get_triangle(1).get_highlighted(), "")


func test_cells_and_sheet_take_the_style_of_the_element() -> void:
	assert_eq(_grimoire.get_cell_style("ember_fox"), "flame")
	assert_eq(_grimoire.get_cell_style("tide_sprite"), "tide", "met or captured, not unknown")
	var sheet := await _open("ember_fox")
	assert_eq(sheet.get_backdrop_style(), "flame")


func test_a_monster_never_met_stays_neutral() -> void:
	var unknown := ""
	for id: String in _grimoire.get_cell_ids():
		if Grimoire.status(_main.player, id) == Grimoire.UNKNOWN:
			unknown = id
			break
	assert_ne(unknown, "")
	assert_eq(_grimoire.get_cell_style(unknown), "")
	var sheet := await _open(unknown)
	assert_eq(sheet.get_backdrop_style(), "")


func test_the_tabs_are_on_screen() -> void:
	var chip := _grimoire.get_tab_chips().get_chip(GrimoireScreen.TAB_OWNED)
	assert_true(chip.is_visible_in_tree())
	assert_true(Rect2(0, 0, 360, 640).encloses(chip.get_global_rect()))


## #702: three bigger cards a row, filters as icons, a sort button.
func test_the_sort_button_reorders_the_grid() -> void:
	var button := _grimoire.get_sort_button()
	assert_eq(button.text, "Tri : Rareté")
	assert_gte(button.size.y, 44.0)
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	assert_eq(_grimoire.get_cell_ids().slice(0, 2), ["tide_sprite", "ember_fox"], "met first, rarest first")
	button.pressed.emit()
	assert_true(_grimoire.is_sort_menu_open())
	for order in GrimoireScreen.SORTS:
		assert_gte(_grimoire.get_sort_row(order).custom_minimum_size.y, 44.0, order)
	assert_eq(_grimoire.get_sort_row("rarity").text, "• Rareté", "the current one is marked")
	_grimoire.go_back()
	assert_false(_grimoire.is_sort_menu_open(), "back closes")
	button.pressed.emit()
	_grimoire.get_sort_row("level").pressed.emit()
	assert_false(_grimoire.is_sort_menu_open(), "one tap picks and closes")
	assert_eq(button.text, "Tri : Niveau")
	assert_eq(_grimoire.get_cell_ids()[0], "ember_fox")
	_grimoire.set_sort("power")
	var insight := TeamInsight.load_from(DataLoader.new())
	var ids := _grimoire.get_cell_ids()
	assert_eq(ids[0], "ember_fox", "owned first, the others last")
	var card := _grimoire.get_cell(ids[0]) as MonsterCard
	assert_eq(card.get_level_text(), "Puiss. %d" % insight.power(_main.player, ids[0]))
	_grimoire.set_sort("name")
	assert_string_starts_with(card.get_level_text(), "Niv.")
	assert_eq(button.text, "Tri : Nom")
	var names := _grimoire.get_shown_ids().filter(func(id: String) -> bool:
		return Grimoire.status(_main.player, id) != Grimoire.UNKNOWN).map(
			func(id: String) -> String: return tr("monster.%s.name" % id))
	assert_eq(names, ["Ondine des Marées", "Renard de Braise"])
	var flame := _grimoire.get_element_chips().get_chip("flame")
	assert_eq(flame.text, "")
	assert_not_null(flame.icon)
	assert_gte(flame.size.y, 44.0)


## #702 review: everything on screen without scrolling sideways, cards early, name before level.
func test_tabs_and_filters_show_whole_and_the_cards_start_high() -> void:
	var area := Rect2(0, 0, 360, 640)
	for chips: FilterChips in [_grimoire.get_tab_chips(), _grimoire.get_element_chips()]:
		for id: String in chips.get_ids():
			var rect := chips.get_chip(id).get_global_rect()
			assert_true(area.encloses(rect), id)
			assert_gte(rect.size.y, 44.0, id)
	var tabs := _grimoire.get_tab_chips()
	assert_almost_eq(tabs.get_chip(GrimoireScreen.TAB_OWNED).size.x,
			tabs.get_chip(GrimoireScreen.TAB_ALL).size.x, 2.0, "equal halves")
	assert_lte(_grimoire.get_cell(_grimoire.get_cell_ids()[0]).get_global_rect().position.y, 285.0)
	var cell := _grimoire.get_cell("ember_fox") as MonsterCard
	var name_label: Label = cell.get_meta(&"label")
	var level := cell.find_children("*", "Label", true, false).filter(
			func(label: Label) -> bool: return label.text.begins_with("Niv"))[0] as Label
	assert_lt(name_label.get_global_rect().position.y, level.get_global_rect().position.y)
