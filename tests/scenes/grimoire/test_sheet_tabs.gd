extends GutTest
## E10-23: the sheet's header, tabs, recap and neighbours, from the Grimoire and the team.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const OWNED := ["ember_fox", "tide_sprite", "granite_ram"]

var _main: Control
var _grimoire: GrimoireScreen
var _sheet: MonsterSheet


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in OWNED.size():
		data["monsters"][OWNED[i]] = {"level": 5 + i, "stars": 0,
				"relics": [null, null], "talents": [null, null, null], "obtained_at": NOW}
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	_main.show_tab("grimoire")
	_grimoire = _main.get_grimoire()
	_grimoire.open_sheet("ember_fox")
	_sheet = _grimoire.get_sheet()
	await wait_process_frames(3)


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_each_tab_shows_its_content_only() -> void:
	assert_eq(_sheet.get_tab(), "stats")
	assert_true(_sheet.get_stat_button("hp").is_visible_in_tree())
	_sheet.get_tab_button("skills").pressed.emit()
	assert_true(_sheet.get_skill_cards()[0].is_visible_in_tree())
	assert_false(_sheet.get_stat_button("hp").is_visible_in_tree())
	_sheet.get_tab_button("story").pressed.emit()
	assert_false(_grimoire.get_upgrade_screen().is_visible_in_tree())
	assert_true(_sheet.get_portrait().is_visible_in_tree(), "the header stays")


func test_the_upgrades_are_under_the_stats() -> void:
	assert_eq(MonsterSheet.TABS, ["stats", "skills", "story"] as Array[String])
	var screen := _grimoire.get_upgrade_screen()
	for control: Control in [screen.get_relic_slot(0), screen.get_talent_node(1)]:
		assert_true(control.is_visible_in_tree(), control.name)
		assert_true(_sheet.get_scroll().is_ancestor_of(control), control.name)
	var stats := _sheet.get_stat_button("hp").get_global_rect().position.y
	assert_gt(screen.get_relic_slot(0).get_global_rect().position.y, stats, "stats on top")
	# #797: the two buttons are pinned under the tabs.
	var view := _sheet.get_scroll().get_global_rect()
	var frame := Rect2(_main.global_position, Vector2(360, 640))
	for button: Button in [screen.get_level_button(), screen.get_awaken_button()]:
		assert_true(button.is_visible_in_tree(), button.name)
		assert_gte(button.get_global_rect().position.y, view.end.y, button.name)
		assert_true(frame.encloses(button.get_global_rect()), button.name)
		assert_gte(button.size.y, 48.0)
	assert_eq(screen.get_level_button().text, "Niveau 6")
	assert_string_contains(screen.get_awaken_short_text(), "/")
	screen.get_talent_node(1).pressed.emit()
	assert_true(screen.get_talent_panel().is_visible_in_tree())


func test_an_upgrade_keeps_the_scroll() -> void:
	_main.player.add_currency("gold", 100000, NOW)
	_main.player.add_souls(100000, NOW)
	_grimoire.open_sheet("ember_fox")
	await wait_process_frames(2)
	_sheet.show_tab("skills")
	await wait_process_frames(2)
	_sheet.get_scroll().scroll_vertical = 40
	var before := _sheet.get_scroll().scroll_vertical
	assert_gt(before, 0, "the skills tab scrolls")
	_grimoire.get_upgrade_screen().level_up()
	await wait_process_frames(2)
	assert_eq(_sheet.get_scroll().scroll_vertical, before)
	_sheet.get_next_button().pressed.emit()
	assert_eq(_sheet.get_scroll().scroll_vertical, 0)


func test_the_arrows_follow_the_list_and_keep_the_tab() -> void:
	var ids := _grimoire.get_shown_ids()
	_grimoire.open_sheet(ids[0])
	assert_true(_sheet.get_previous_button().disabled)
	_sheet.get_tab_button("story").pressed.emit()
	_sheet.get_next_button().pressed.emit()
	assert_eq(_sheet.get_monster_id(), ids[1])
	assert_eq(_sheet.get_tab(), "story")
	_sheet.get_previous_button().pressed.emit()
	assert_eq(_sheet.get_monster_id(), ids[0])


func test_a_swipe_goes_to_the_next_one() -> void:
	var ids := _grimoire.get_shown_ids()
	_grimoire.open_sheet(ids[0])
	for entry: Array in [[true, 200.0], [false, 60.0]]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = entry[0]
		event.position = Vector2(entry[1], 20)
		_sheet.get_header().gui_input.emit(event)
	assert_eq(_sheet.get_monster_id(), ids[1])


func test_an_upgrade_stays_on_its_tab() -> void:
	_main.player.add_currency("gold", 100000, NOW)
	_main.player.add_souls(100000, NOW)
	var screen := _grimoire.get_upgrade_screen()
	screen.level_up()
	assert_eq(_sheet.get_tab(), "stats")
	assert_string_starts_with(_sheet.get_progress_text(), "Niveau 6")
	screen.get_relic_slot(0).pressed.emit()
	_back()
	assert_false(screen.get_relic_panel().visible)
	assert_true(_grimoire.is_sheet_open())


func test_the_recap_leads_to_the_book() -> void:
	_sheet.get_info_button().pressed.emit()
	assert_true(_sheet.is_recap_shown())
	_back()
	assert_false(_sheet.is_recap_shown())
	_sheet.get_info_button().pressed.emit()
	_sheet.get_chapter_button("roles").pressed.emit()
	assert_eq(_main.get_book().get_chapter(), "roles")


func test_an_unowned_monster_offers_stats_and_story() -> void:
	_grimoire.open_sheet("storm_hare")
	assert_false(_sheet.get_tab_button("skills").visible)
	assert_false(_grimoire.get_upgrade_screen().is_visible_in_tree(), "nothing to upgrade")
	assert_eq(_sheet.get_stats_text(), "À capturer")


func test_the_frame_wears_the_rarity() -> void:
	assert_eq(_sheet.get_frame_color(), MonsterSheet.RARITY_COLORS["common"])


func test_the_stats_and_slots_show_without_scroll() -> void:
	_grimoire.open_sheet("ember_fox")
	await wait_process_frames(4)
	var view := _sheet.get_scroll().get_global_rect()
	var slot := _grimoire.get_upgrade_screen().get_relic_slot(0)
	assert_lte(slot.get_global_rect().end.y, view.end.y)


func test_the_upgrade_buttons_belong_to_the_stats_tab() -> void:
	_grimoire.open_sheet("ember_fox")
	await wait_process_frames(4)
	var screen := _grimoire.get_upgrade_screen()
	var bottom := _sheet.get_scroll().get_global_rect().end.y
	for tab: String in ["skills", "story"]:
		_sheet.show_tab(tab)
		await wait_process_frames(2)
		assert_false(screen.get_level_button().is_visible_in_tree(), tab)
		assert_false(screen.get_awaken_button().is_visible_in_tree(), tab)
		assert_gt(_sheet.get_scroll().get_global_rect().end.y, bottom, tab)
	_sheet.show_tab("stats")
	await wait_process_frames(2)
	assert_true(screen.get_level_button().is_visible_in_tree())


func test_header_and_tabs_fit_the_screen() -> void:
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	for control: Control in [_sheet.get_close_button(), _sheet.get_info_button(),
			_sheet.get_previous_button(), _sheet.get_next_button(),
			_sheet.get_tab_button("stats"), _sheet.get_tab_button("story")]:
		assert_true(screen.encloses(control.get_global_rect()))
		assert_gte(control.get_global_rect().size.y, 48.0)


## #797: the landscape of the element, the bars against the best of the game, the lineage chip.
func test_the_sheet_shows_its_element_and_how_it_compares() -> void:
	assert_string_ends_with(_sheet.get_landscape(), "el_flame.png")
	for stat: String in MonsterSheet.STATS:
		assert_between(_sheet.get_stat_share(stat), 0.1, 1.0, stat)
	_sheet.get_lineage_chip().pressed.emit()
	assert_eq(_main.get_book().get_chapter(), "lineages")


func test_an_unowned_monster_says_where_to_find_it() -> void:
	_grimoire.open_sheet("storm_hare")
	var shown := _sheet.find_children("*", "Label", true, false).filter(
			func(label: Label) -> bool: return label.is_visible_in_tree()).map(
			func(label: Label) -> String: return label.text)
	# #808: a region still in the Mist keeps its name.
	assert_string_contains("|".join(PackedStringArray(shown)), tr("ui.region.hidden_place"))
	assert_false(_sheet.get_pinned_box().visible)
	assert_string_ends_with(_sheet.get_landscape(), "el_storm.png")
