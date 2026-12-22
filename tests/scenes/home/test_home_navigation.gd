extends GutTest
## E7-2, E10-8: bottom bar with 5 tabs, one card per mode, locked modes with their condition.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _quits := 0


func before_each() -> void:
	_quits = 0


## `bench` monsters are owned but in no team.
func _open(rank := 1, chapters := 0, bench: Array[String] = [], with_team := false) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for id in bench:
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	data["storyteller"]["rank"] = rank
	if with_team:
		# A complete team: the Événements "!" needs one, like the fight buttons (E10-62).
		for i in 5:
			var id: String = ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"][i]
			data["monsters"][id] = {"level": 30, "stars": 0, "relics": [null, null],
					"talents": [null, null, null], "obtained_at": NOW}
			data["team"].append({"monster_id": id, "row": floori(i / 3.0), "col": i % 3})
	# A chapter is finished when the last level of its region is won.
	for i in chapters:
		data["campaign"]["stars"][["dunes_20", "archipelago_20"][i]] = 1
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: _quits += 1
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func _tab(tab: String) -> Button:
	return _main.get_nav_bar().get_tab_button(tab)


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_five_tabs_at_the_bottom_adventure_raised_in_the_middle() -> void:
	await _open()
	var nav: NavBar = _main.get_nav_bar()
	assert_eq(NavBar.TABS, ["storyteller", "grimoire", "home", "events",
			"shop"] as Array[String])
	for tab in NavBar.TABS:
		assert_not_null(_tab(tab).icon, tab)
		if tab != "home":
			assert_gt(_tab("home").size.y, _tab(tab).size.y, tab)
			assert_gte(_tab(tab).size.y, 56.0, tab)
	assert_eq(nav.get_current(), "home")
	assert_eq(nav.get_caption(), "Aventure")
	assert_gt(nav.get_global_rect().position.y, 640.0 * 0.8)


func test_the_top_bar_shows_rank_xp_and_currencies() -> void:
	await _open(4)
	var home: HomeScreen = _main.get_home()
	assert_eq(home.get_rank_text(), "Rang 4")
	assert_eq(home.get_xp_bar().max_value,
			float(Leveling.load_from(DataLoader.new()).rank_xp_to_next(4)))
	_main.player.add_currency("gold", 1234, NOW)
	_main.show_home()
	for currency in HomeScreen.CURRENCIES:
		assert_eq(home.get_chip(currency).get_amount_text(),
				NumberFormat.compact(_main.player.get_currency(currency)), currency)
	(home.get_chip("gold").get_meta(&"info") as Button).pressed.emit()
	assert_true(InfoTooltip.close_open())


## #523: each currency pill is a full touch target, not just its inside.
func test_the_pills_are_full_touch_targets() -> void:
	await _open()
	for currency: String in HomeScreen.CURRENCIES:
		var chip: CurrencyChip = _main.get_home().get_chip(currency)
		var info: Button = chip.get_meta(&"info")
		assert_gte(info.get_global_rect().size.y, 48.0, currency)
		assert_eq(info.get_global_rect(), chip.get_global_rect(), currency)


## #542: a region name too long for Play gives its short one, never a cut one.
func test_a_long_region_name_is_not_cut_on_play() -> void:
	await _open()
	var home: HomeScreen = _main.get_home()
	home.show_next_level("granite_forges", 3, 6, 60)
	assert_eq(home.get_play_button().text, "Jouer
Niv. 3 · Forges · 6/60 étoiles")
	home.show_next_level("amber_dunes", 1, 0, 60)
	assert_eq(home.get_play_button().text, "Jouer
Niv. 1 · Dunes · 0/60 étoiles")


func test_play_names_the_next_level_and_shows_it_on_the_map() -> void:
	await _open(1, 0, ["ember_fox"])
	var home: HomeScreen = _main.get_home()
	assert_eq(home.get_play_button().text, "Jouer\nNiv. 1 · Dunes · 0/60 étoiles")
	assert_eq(home.get_stars_text(), "0/60 étoiles")
	_main.player.record_level_stars("dunes_01", 2, NOW)
	_main.show_home()
	assert_string_contains(home.get_play_button().text, "Niv. 2 ·")
	assert_eq(home.get_stars_text(), "2/60 étoiles")
	home.get_play_button().pressed.emit()
	assert_true(_main.get_campaign().visible)
	var map: CampaignScreen = _main.get_campaign()
	assert_false(map.get_level_panel().visible, "the player picks the level (E10-29)")
	assert_true(map.get_current_cell().is_current())
	assert_eq(map.get_current_cell(), map.get_cell("dunes_02"))
	await wait_process_frames(4)
	assert_true(map.get_scroll().get_global_rect().encloses(
			map.get_current_cell().get_global_rect()), "scrolled to the node")
	assert_false(map.get_cell("dunes_01").is_current())
	map.get_current_cell().pressed.emit()
	assert_true(map.get_level_panel().visible)


func test_a_new_player_sees_what_is_locked_and_why() -> void:
	await _open()
	var home: HomeScreen = _main.get_home()
	assert_eq(home.get_quests_status(), "Rang de Conteur 3 : 1/3")
	assert_eq(home.get_quests_name_text(), "1/3")
	watch_signals(home)
	home.get_quests_button().pressed.emit()
	assert_eq(home.get_notice_text(), "Rang de Conteur 3 : 1/3")
	assert_signal_not_emitted(home, "quests_requested")
	# Both tabs open all the same (E11-9): locked content says its condition inside.
	_tab("events").pressed.emit()
	assert_eq(_main.get_nav_bar().get_current(), "events")
	assert_string_contains(_main.get_events().get_card_text("well"), "Rang de Conteur 5 : 1/5")
	assert_false(_main.get_nav_bar().has_badge("events"))
	_tab("shop").pressed.emit()
	assert_eq(_main.get_nav_bar().get_caption(), "Marché")
	assert_string_contains(_main.get_market().get_text(), "Bientôt")
	assert_false(_main.get_nav_bar().has_badge("shop"))


## The thresholds of the GDD, read by the screens from data/.
func test_modes_open_with_progress() -> void:
	var rules := UnlockRules.load_from(DataLoader.new())
	var cases := [[2, 0, []], [3, 0, ["quests"]], [5, 0, ["quests", "well"]],
			[10, 0, ["quests", "well", "echo"]], [1, 1, ["titan"]]]
	for case: Array in cases:
		for mode in ["quests", "well", "echo", "titan"]:
			assert_eq(rules.is_unlocked(mode, case[0], case[1]), mode in case[2],
					"%s at rank %d, chapter %d" % [mode, case[0], case[1]])


func test_unlocked_events_show_in_their_tab() -> void:
	await _open(10, 0, [], true)
	var nav: NavBar = _main.get_nav_bar()
	assert_eq(_main.get_home().get_quests_status(), "")
	assert_true(nav.has_badge("events"), "attempts left")
	_tab("events").pressed.emit()
	assert_eq(nav.get_current(), "events")
	assert_eq(nav.get_caption(), "Événements")
	assert_false(_main.get_events().get_card("well").disabled)


func test_the_titan_opens_on_its_own() -> void:
	await _open(1, 1)
	_tab("events").pressed.emit()
	_main.get_events().get_card("titan").pressed.emit()
	assert_eq(_main.get_boss().get_boss_shown(), "titan")
	assert_false(_main.get_boss().get_fight_button("echo").visible)


func test_the_chest_says_when_there_is_nothing_to_collect() -> void:
	await _open()
	_main.get_home().get_chest().pressed.emit()
	assert_eq(_main.get_nav_bar().get_notice_text(), "Rien à récupérer pour l'instant.")
	assert_false(_main.get_expedition_popup().visible)


func test_the_chest_collects_the_gains() -> void:
	await _open(1, 0, ["ember_fox"])
	var chest: AfkChest = _main.get_home().get_chest()
	_main.clock = func() -> int: return NOW + 7200
	chest.pressed.emit()
	assert_true(_main.get_expedition_popup().visible)
	_main.collect_expeditions()
	assert_false(chest.is_claimable())


## E10-62: the tab's "!" follows the card's, so it stays until the new monster's sheet is opened.
func test_a_new_monster_is_marked_until_its_sheet_is_opened() -> void:
	await _open()
	var nav: NavBar = _main.get_nav_bar()
	assert_false(nav.has_badge("grimoire"))
	_main.player.grant_starter_team([{"monster_id": "sun_cobra", "row": 0, "col": 0}], NOW)
	_main.show_home()
	assert_true(nav.has_badge("grimoire"))
	_tab("grimoire").pressed.emit()
	assert_true(nav.has_badge("grimoire"), "visiting the tab is not enough: the card still has its \"!\"")
	assert_true(_main.get_grimoire().has_upgrade_badge("sun_cobra"))
	_main.get_grimoire().open_sheet("sun_cobra")
	_main.get_grimoire().close_sheet()
	assert_false(nav.has_badge("grimoire"), "its sheet was opened")


func test_tabs_switch_screens_and_back_returns_home() -> void:
	await _open()
	for tab in ["storyteller", "grimoire"]:
		_tab(tab).pressed.emit()
		assert_false(_main.is_home_shown(), tab)
		assert_eq(_main.get_nav_bar().get_current(), tab)
		assert_true(_main.get_nav_bar().visible)
	_back()
	assert_true(_main.is_home_shown())
	assert_eq(_main.get_nav_bar().get_current(), "home")
	assert_eq(_quits, 0)


func test_the_bar_is_hidden_during_placement_and_fight() -> void:
	await _open()
	_main.get_play_button().pressed.emit()
	assert_false(_main.get_nav_bar().visible)
	_back()
	assert_true(_main.get_nav_bar().visible)


func test_settings_open_and_close() -> void:
	await _open()
	var home: HomeScreen = _main.get_home()
	home.get_settings_button().pressed.emit()
	assert_true(home.is_settings_open())
	_back()
	assert_false(home.is_settings_open())
	assert_eq(_quits, 0)
	home.get_settings_button().pressed.emit()
	home.get_close_button().pressed.emit()
	assert_false(home.is_settings_open())


func test_targets_are_big_apart_and_on_screen() -> void:
	await _open()
	var home: HomeScreen = _main.get_home()
	var rects: Array[Rect2] = [home.get_play_button().get_global_rect(),
			home.get_settings_button().get_global_rect(),
			home.get_quests_button().get_global_rect(), home.get_chest().get_global_rect(),
			home.get_profile_button().get_global_rect()]
	for tab in NavBar.TABS:
		rects.append(_tab(tab).get_global_rect())
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	# The tabs are packed side by side: apart means not overlapping for them.
	for i in rects.size():
		assert_gte(rects[i].size.x, 48.0, "target %d" % i)
		assert_gte(rects[i].size.y, 48.0, "target %d" % i)
		assert_true(screen.encloses(rects[i]), "target %d on screen" % i)
		for j in range(i + 1, rects.size()):
			var margin := 0.0 if i >= 4 else 7.9
			assert_false(rects[i].grow(margin).intersects(rects[j]), "targets %d and %d" % [i, j])
	assert_gt(home.get_play_button().get_global_rect().position.y, screen.position.y + 640.0 * 0.7)


func test_the_screens_follow_the_data() -> void:
	await _open(1)
	var rows := DataLoader.new().load_table("mode_unlocks")
	rows["quests"]["rank"] = 0
	var rules := UnlockRules.new(DataLoader.new(), rows)
	var home: HomeScreen = _main.get_home()
	home.setup(rules)
	home.show_progress(1, 0)
	assert_eq(home.get_quests_status(), "")


func test_settings_sit_on_the_right_edge_apart_from_quests() -> void:
	await _open()
	var home: HomeScreen = _main.get_home()
	var settings := home.get_settings_button().get_global_rect()
	var quests := home.get_quests_button().get_global_rect()
	var middle: float = _main.global_position.x + 180.0
	assert_gt(settings.position.x, middle)
	assert_lt(quests.end.x, middle)
	var profile := home.get_profile_button().get_global_rect()
	var letter := home.get_letter_button().get_global_rect()
	assert_almost_eq(letter.position.y, quests.position.y, 0.1)
	assert_almost_eq(letter.position.x, settings.position.x, 0.1)
	assert_gt(settings.position.y, letter.end.y, "the news above the settings")
	assert_lt(profile.end.y, quests.position.y, "the profile is the avatar of the top bar")


## E11-6: a tap on a pill tells what the currency is for and opens where it is earned (#579: no "+").
func test_a_pill_leads_to_where_its_currency_is_earned() -> void:
	await _open(12, 0, ["ember_fox"])
	var home: HomeScreen = _main.get_home()
	for currency: String in HomeScreen.CURRENCIES:
		assert_false(home.get_chip(currency).has_meta(&"plus"), "no + on %s" % currency)
	home.get_chip("gold").get_meta(&"info").pressed.emit()
	_tooltip().get_actions()[0].pressed.emit()
	assert_true(_main.get_campaign().visible, "gold: the campaign")
	_main.show_home()
	home.get_chip("mist_shards").get_meta(&"info").pressed.emit()
	_tooltip().get_actions()[0].pressed.emit()
	assert_false(_main.is_home_shown(), "mist shards: Événements")
	_main.show_home()
	(home.get_chip("scales").get_meta(&"info") as Button).pressed.emit()
	assert_true(InfoTooltip.is_open())
	var tooltip: InfoTooltip = home.get_tree().get_nodes_in_group(&"__none").front() \
			if false else _tooltip()
	var actions := tooltip.get_actions()
	assert_eq(actions.map(func(b: Button) -> String: return b.text),
			[tr("ui.home.earn"), tr("ui.home.book")])
	await wait_process_frames(2)
	assert_eq((actions[0] as Button).size, (actions[1] as Button).size, "actions line up")
	(actions[1] as Button).pressed.emit()
	assert_false(InfoTooltip.is_open())
	assert_eq(_main.get_book().get_chapter(), "currencies")


## #579: the amount has the whole pill, big values included.
func test_big_amounts_fit_their_pill() -> void:
	await _open(12, 0, ["ember_fox"])
	var home: HomeScreen = _main.get_home()
	for amount: int in [99999, 1200000]:
		for currency: String in HomeScreen.CURRENCIES:
			home.get_chip(currency).show_amount(currency, amount)
		await wait_seconds(CurrencyChip.TICK_SECONDS + 0.2)
		for currency: String in HomeScreen.CURRENCIES:
			var chip := home.get_chip(currency)
			assert_lte(chip.get_combined_minimum_size().x, chip.size.x, "%s %d" % [currency, amount])
			assert_eq(chip.get_amount_text(), NumberFormat.compact(amount))


func _tooltip() -> InfoTooltip:
	return _main.get_parent().find_children("*", "", true, false).filter(
			func(node: Node) -> bool: return node is InfoTooltip).front()
