extends GutTest
## E7-2, E10-8: bottom bar with 7 tabs, one card per mode, locked modes with their condition.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _quits := 0


func before_each() -> void:
	_quits = 0


## `bench` monsters are owned but in no team.
func _open(rank := 1, chapters := 0, bench: Array[String] = []) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for id in bench:
		data["monsters"][id] = {"level": 1, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	data["storyteller"]["rank"] = rank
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


func _card(mode: String) -> ModeCard:
	return _main.get_home().get_card(mode)


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_seven_tabs_at_the_bottom_adventure_raised_in_the_middle() -> void:
	await _open()
	var nav: NavBar = _main.get_nav_bar()
	assert_eq(NavBar.TABS, ["team", "grimoire", "expeditions", "home", "well", "echo",
			"titan"] as Array[String])
	for tab in NavBar.TABS:
		assert_not_null(_tab(tab).icon, tab)
		if tab != "home":
			assert_gt(_tab("home").size.y, _tab(tab).size.y, tab)
			assert_gte(_tab(tab).size.y, 56.0, tab)
	assert_eq(nav.get_current(), "home")
	assert_eq(nav.get_caption(), "Aventure")
	assert_gt(nav.get_global_rect().position.y, 640.0 * 0.8)


func test_one_card_per_mode() -> void:
	await _open()
	var titles := []
	for mode in HomeScreen.MODES:
		titles.append(_card(mode).get_title())
	assert_eq(titles, ["Campagne", "Expéditions", "Quêtes du jour", "Écho du jour", "Titan",
			"Puits de l'Oubli"])


func test_a_new_player_sees_what_is_locked_and_why() -> void:
	await _open()
	assert_false(_card("campaign").is_locked())
	assert_false(_card("expeditions").is_locked())
	var conditions := {"quests": "Rang de Conteur 3", "well": "Rang de Conteur 5",
			"echo": "Rang de Conteur 10", "titan": "Après le chapitre 1"}
	for mode: String in conditions:
		assert_true(_card(mode).is_locked(), mode)
		assert_eq(_card(mode).get_status(), "Verrouillé\n" + conditions[mode], mode)
	var nav: NavBar = _main.get_nav_bar()
	for tab: String in ["well", "echo", "titan"]:
		assert_true(nav.is_locked(tab), tab)
		assert_eq(_tab(tab).icon, UiIcons.texture("lock", 24), tab)
		_tab(tab).pressed.emit()
		assert_eq(nav.get_notice_text(), conditions[tab], tab)
		assert_true(_main.is_home_shown(), tab)
		assert_eq(nav.get_current(), "home", tab)
		assert_false(nav.has_badge(tab), tab)


## The thresholds of the GDD, read by the screens from data/.
func test_modes_open_with_progress() -> void:
	var rules := UnlockRules.load_from(DataLoader.new())
	var cases := [[2, 0, []], [3, 0, ["quests"]], [5, 0, ["quests", "well"]],
			[10, 0, ["quests", "well", "echo"]], [1, 1, ["titan"]]]
	for case: Array in cases:
		for mode in ["quests", "well", "echo", "titan"]:
			assert_eq(rules.is_unlocked(mode, case[0], case[1]), mode in case[2],
					"%s at rank %d, chapter %d" % [mode, case[0], case[1]])


func test_unlocked_tabs_lose_their_condition() -> void:
	await _open(10)
	var nav: NavBar = _main.get_nav_bar()
	assert_false(nav.is_locked("well"))
	assert_false(nav.is_locked("echo"))
	assert_true(nav.is_locked("titan"))
	assert_false(_card("echo").is_locked())
	assert_true(nav.has_badge("echo"), "attempts left")
	_tab("echo").pressed.emit()
	assert_eq(nav.get_current(), "echo")
	assert_eq(nav.get_caption(), "Écho")
	assert_eq(nav.get_notice_text(), "")


func test_the_titan_opens_on_its_own() -> void:
	await _open(1, 1)
	assert_false(_main.get_nav_bar().is_locked("titan"))
	assert_true(_main.get_nav_bar().is_locked("echo"))
	_tab("titan").pressed.emit()
	assert_eq(_main.get_boss().get_boss_shown(), "titan")
	assert_false(_main.get_boss().get_fight_button("echo").visible)


func test_the_expeditions_tab_offers_gains_or_says_there_are_none() -> void:
	await _open()
	var nav: NavBar = _main.get_nav_bar()
	_tab("team").pressed.emit()
	_tab("expeditions").pressed.emit()
	assert_eq(nav.get_notice_text(), "Rien à récupérer pour l'instant.")
	assert_false(nav.has_badge("expeditions"))
	assert_eq(nav.get_current(), "team")


func test_the_expeditions_tab_collects_over_the_current_screen() -> void:
	await _open(1, 0, ["ember_fox"])
	var nav: NavBar = _main.get_nav_bar()
	_tab("team").pressed.emit()
	_main.clock = func() -> int: return NOW + 7200
	_tab("expeditions").pressed.emit()
	assert_true(_main.get_expedition_popup().visible)
	assert_true(nav.has_badge("expeditions"))
	_main.collect_expeditions()
	assert_false(nav.has_badge("expeditions"))
	assert_eq(nav.get_current(), "team")


func test_a_new_monster_is_marked_until_the_grimoire_is_seen() -> void:
	await _open()
	var nav: NavBar = _main.get_nav_bar()
	assert_false(nav.has_badge("grimoire"))
	_main.player.grant_starter_team([{"monster_id": "ember_fox", "row": 0, "col": 0}], NOW)
	_main.show_home()
	assert_true(nav.has_badge("grimoire"))
	_tab("grimoire").pressed.emit()
	assert_false(nav.has_badge("grimoire"))


func test_tabs_switch_screens_and_back_returns_home() -> void:
	await _open()
	for tab in ["team", "grimoire"]:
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
			home.get_settings_button().get_global_rect()]
	for tab in NavBar.TABS:
		rects.append(_tab(tab).get_global_rect())
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	# The seven tabs are packed side by side: apart means not overlapping for them.
	for i in rects.size():
		assert_gte(rects[i].size.x, 48.0, "target %d" % i)
		assert_gte(rects[i].size.y, 48.0, "target %d" % i)
		assert_true(screen.encloses(rects[i]), "target %d on screen" % i)
		for j in range(i + 1, rects.size()):
			var margin := 0.0 if i >= 2 else 7.9
			assert_false(rects[i].grow(margin).intersects(rects[j]), "targets %d and %d" % [i, j])
	for mode in HomeScreen.MODES:
		var card := _card(mode).get_global_rect()
		assert_true(screen.encloses(card), mode)
		assert_false(card.intersects(home.get_play_button().get_global_rect()), mode)
	assert_gt(home.get_play_button().get_global_rect().position.y, screen.position.y + 640.0 * 0.7)


func test_the_screens_follow_the_data() -> void:
	await _open(1)
	var rows := DataLoader.new().load_table("mode_unlocks")
	rows["well"]["rank"] = 7
	rows["quests"]["rank"] = 0
	var rules := UnlockRules.new(DataLoader.new(), rows)
	var home: HomeScreen = _main.get_home()
	home.setup(rules)
	home.show_progress(1, 0)
	assert_eq(_card("well").get_status(), "Verrouillé\nRang de Conteur 7")
	assert_false(_card("quests").is_locked())
