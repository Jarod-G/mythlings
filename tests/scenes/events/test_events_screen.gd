extends GutTest
## E11-9, E11-10: the Événements tab: one card per event, the open ones with their boss, state and
## countdown, the others "Bientôt".

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _hub: EventsScreen
var _quits := 0


func before_each() -> void:
	_quits = 0


func _open(rank := 10, chapters := 1) -> void:
	# One game at a time: two homes alive would leave the frame rate capped.
	if is_instance_valid(_main):
		_main.get_parent().free()
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	# A complete team: the Événements "!" needs one, like the fight buttons (E10-62).
	for i in 5:
		var id: String = ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"][i]
		data["monsters"][id] = {"level": 30, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": id, "row": floori(i / 3.0), "col": i % 3})
	if chapters > 0:
		data["campaign"]["stars"]["dunes_20"] = 1
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: _quits += 1
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.get_nav_bar().get_tab_button("events").pressed.emit()
	_hub = _main.get_events()
	await wait_process_frames(2)


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_the_boss_cards_show_their_boss_attempts_and_badge() -> void:
	await _open()
	assert_true(_hub.visible)
	var day := GameDay.of(NOW)
	var bosses := {"echo": Echo.load_from(DataLoader.new()).of_day(day)["boss_id"],
			"titan": Titan.load_from(DataLoader.new()).of_day(day)["boss_id"]}
	for boss: String in bosses:
		var text := _hub.get_card_text(boss)
		assert_string_contains(text, tr("event.%s.name" % boss))
		assert_string_contains(text, tr("monster.%s.name" % bosses[boss]))
		assert_string_contains(text, "3 / ")
		assert_true(_hub.has_badge(boss), boss)
		assert_false(_hub.get_card(boss).disabled, boss)
		assert_false(_hub.get_stage(boss).get_portrait().is_silhouette(), boss)


func test_open_events_count_down_to_their_reset() -> void:
	await _open()
	var left := GameDay.next_reset(NOW) - NOW
	assert_string_contains(_hub.get_card_text("echo"), _hub.countdown_text(left))
	assert_true(_hub.get_countdown("titan").visible)
	assert_false(_hub.get_countdown("well").visible, "the Well never renews")
	assert_eq(_hub.countdown_text(3 * 3600 + 61), "Nouveau dans 3 h 02 min")
	assert_eq(_hub.countdown_text(2 * 86400 + 5 * 3600), "Nouveau dans 2 j 5 h")


func test_the_cards_show_the_element_the_affix_and_the_guardian() -> void:
	await _open()
	var day := GameDay.of(NOW)
	var element: String = Echo.load_from(DataLoader.new()).of_day(day)["element"]
	var affix: String = Titan.load_from(DataLoader.new()).of_day(day)["affix"]
	assert_string_contains(_hub.get_card_text("echo"), tr("element.%s.name" % element))
	assert_string_contains(_hub.get_card_text("titan"), tr("affix.%s.name" % affix))
	assert_string_contains(_hub.get_card_text("well"), tr("monster.bennu_phoenix.name"))


func test_events_not_built_yet_are_soon_cards() -> void:
	await _open()
	assert_string_contains(_hub.get_card_text("balanced_titan"),
			"Bientôt\nAprès le chapitre 3 : 1/3")
	assert_string_contains(_hub.get_card_text("limited"),
			"Bientôt\n%s" % tr("event.limited.teaser"))
	for id: String in ["balanced_titan", "seasonal_well", "limited"]:
		assert_true(_hub.get_card(id).disabled, id)
		assert_false(_hub.has_badge(id), id)


func test_a_locked_event_says_soon_and_has_no_countdown() -> void:
	await _open(1, 0)
	assert_string_contains(_hub.get_card_text("echo"), "Bientôt · Rang de Conteur 10 : 1/10")
	assert_false(_hub.get_countdown("echo").visible)
	assert_true(_hub.get_stage("echo").get_portrait().is_silhouette())


func test_each_card_opens_its_screen_and_back_returns_to_the_hub() -> void:
	for boss: String in ["echo", "titan"]:
		await _open()
		_hub.get_card(boss).pressed.emit()
		assert_false(_hub.visible, boss)
		assert_true(_main.get_boss().visible, boss)
		assert_eq(_main.get_boss().get_boss_shown(), boss)
		assert_eq(_main.get_nav_bar().get_current(), "events")
		_back()
		assert_true(_hub.visible, boss)
		assert_false(_main.get_boss().visible, boss)
		_back()
		assert_true(_main.is_home_shown(), boss)
		assert_eq(_quits, 0)


func test_the_tab_returns_to_the_hub() -> void:
	await _open()
	_hub.get_card("echo").pressed.emit()
	_main.get_nav_bar().get_tab_button("events").pressed.emit()
	assert_true(_hub.visible)
	assert_false(_main.get_boss().visible)


func test_a_locked_boss_tells_its_condition_and_stays_shut() -> void:
	await _open(10, 0)
	assert_true(_hub.get_card("titan").disabled)
	assert_false(_hub.has_badge("titan"))
	assert_string_contains(_hub.get_card_text("titan"), "Après le chapitre 1 : 0/1")
	assert_false(_hub.get_card("echo").disabled)


func test_a_new_player_opens_the_tab_and_reads_every_condition() -> void:
	await _open(1, 0)
	assert_true(_hub.visible)
	assert_false(_main.get_nav_bar().has_badge("events"))
	assert_true(_hub.get_card("well").disabled)
	assert_string_contains(_hub.get_card_text("well"), "Rang de Conteur 5 : 1/5")
	assert_string_contains(_hub.get_card_text("echo"), "Rang de Conteur 10 : 1/10")
	assert_string_contains(_hub.get_card_text("titan"), "Après le chapitre 1 : 0/1")


func test_the_well_card_shows_the_floor_and_back_returns_to_the_hub() -> void:
	await _open()
	assert_string_contains(_hub.get_card_text("well"), "Étage 1")
	_hub.get_card("well").pressed.emit()
	assert_true(_main.get_well().visible)
	assert_false(_hub.visible)
	assert_eq(_main.get_nav_bar().get_current(), "events")
	_back()
	assert_true(_hub.visible)
	_hub.get_card("well").pressed.emit()
	_main.get_well().get_back_button().pressed.emit()
	assert_true(_hub.visible)
	assert_false(_main.get_well().visible)


func test_the_tab_has_a_badge_while_an_attempt_is_left() -> void:
	await _open(1, 1)
	assert_true(_main.get_nav_bar().has_badge("events"), "Titan attempts")


func test_the_cards_fit_above_the_bar() -> void:
	await _open()
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	var scroll: ScrollContainer = _hub.get_card("titan").get_parent().get_parent()
	assert_lte(scroll.get_global_rect().end.y,
			_main.get_nav_bar().get_global_rect().position.y)
	var previous: Rect2 = _hub.get_card("well").get_global_rect()
	assert_true(screen.encloses(previous), "the first card shows whole")
	for boss: String in ["echo", "titan"]:
		var rect := _hub.get_card(boss).get_global_rect()
		assert_gte(rect.size.y, 160.0)
		assert_gte(rect.position.y - previous.end.y, 8.0)
		previous = rect
	for boss: String in ["well", "echo", "titan"]:
		scroll.ensure_control_visible(_hub.get_card(boss))
		await wait_process_frames(2)
		assert_true(_hub.get_card(boss).get_global_rect().encloses(
				_hub.get_line(boss).get_global_rect()), boss)
		assert_true(_hub.get_card(boss).get_global_rect().encloses(
				_hub.get_stage(boss).get_global_rect()), boss)


func test_adventure_is_exactly_in_the_middle() -> void:
	await _open()
	var nav: NavBar = _main.get_nav_bar()
	assert_almost_eq(nav.get_tab_button("home").get_global_rect().get_center().x,
			_main.get_global_rect().get_center().x, 0.5)
	for tab: String in ["team", "grimoire", "events", "shop"]:
		assert_almost_eq(nav.get_tab_button(tab).size.x, nav.get_tab_button("team").size.x, 1.0, tab)


func test_the_tab_has_no_badge_without_a_complete_team() -> void:
	await _open(1, 1)
	assert_true(_main.get_nav_bar().has_badge("events"))
	var data: Dictionary = _main.player.to_dict()
	data["team"] = data["team"].slice(0, 4)
	_main.player = PlayerState.from_dict(data)
	_main.show_home()
	assert_false(_main.get_nav_bar().has_badge("events"), "same condition as the fight buttons")
