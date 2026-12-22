extends GutTest
## E11-9, E11-10, E17-1: the Événements tab: three tabs, one card per event with its state, sorted,
## and the reset line of each tab.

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


func test_three_tabs_with_the_count_of_what_waits() -> void:
	await _open()
	assert_eq(_hub.get_tab(), "daily")
	assert_eq(_hub.get_tab_button("daily").text, "Jour 4")
	assert_eq(_hub.get_tab_button("weekly").text, "Semaine 3")
	assert_eq(_hub.get_tab_button("monthly").text, "Mois")
	assert_eq(_hub.get_shown_ids(), ["echo", "challenge", "well", "garden", "fishing", "race"])
	_hub.get_tab_button("weekly").pressed.emit()
	assert_eq(_hub.get_shown_ids(), ["titan", "mine", "lost_echoes", "rare_hunt", "balanced_titan"])
	_hub.get_tab_button("monthly").pressed.emit()
	assert_eq(_hub.get_shown_ids(), ["arena", "limited", "seasonal_well"])
	assert_eq(EventBoard.PERIODS.filter(func(period: String) -> bool:
			return _hub.get_tab_button(period).button_pressed), ["monthly"])


func test_each_tab_tells_its_reset() -> void:
	await _open()
	assert_eq(_hub.reset_text("daily", 6 * 3600 + 12 * 60), "Réinitialisation dans 6 h 12")
	assert_eq(_hub.reset_text("weekly", 2 * 86400 + 4 * 3600), "Lundi · 2 j 4 h")
	assert_eq(_hub.reset_text("monthly", 18 * 86400), "18 jours")
	assert_eq(_hub.reset_text("monthly", 3600), "1 jour")
	var board := EventBoard.load_from(DataLoader.new())
	for period: String in EventBoard.PERIODS:
		_hub.get_tab_button(period).pressed.emit()
		assert_eq(_hub.get_reset_line(),
				_hub.reset_text(period, board.period_reset_in(period, NOW)), period)


func test_the_boss_cards_show_their_boss_attempts_weakness_and_badge() -> void:
	await _open()
	var day := GameDay.of(NOW)
	var bosses := {"echo": Echo.load_from(DataLoader.new()).of_day(day)["boss_id"],
			"titan": Titan.load_from(DataLoader.new()).of_day(day)["boss_id"]}
	for boss: String in bosses:
		var text := _hub.get_card_text(boss)
		assert_string_contains(text, tr("event.%s.name" % boss))
		assert_string_contains(text, tr("monster.%s.name" % bosses[boss]))
		assert_string_contains(text, "3 / ")
		assert_string_contains(text, "Faible : ")
		assert_true(_hub.has_badge(boss), boss)
		assert_false(_hub.get_card(boss).disabled, boss)
		assert_false(_hub.get_card(boss).get_portrait().is_silhouette(), boss)
	var affix: String = Titan.load_from(DataLoader.new()).of_day(day)["affix"]
	assert_string_contains(_hub.get_card_text("titan"), tr("affix.%s.name" % affix))


func test_the_well_card_shows_its_guardian_and_progress() -> void:
	await _open()
	var text := _hub.get_card_text("well")
	assert_string_contains(text, tr("monster.bennu_phoenix.name"))
	assert_string_contains(text, "Étage 1 / ")
	assert_true(_hub.get_card("well").get_progress().visible)
	assert_false(_hub.get_card("echo").get_progress().visible)
	assert_false(_hub.has_badge("well"))


func test_a_done_event_is_checked_and_goes_last() -> void:
	await _open()
	for i in 3:
		_main.player.record_echo_attempt(GameDay.of(NOW), 10, "flame", 1, NOW, 0)
	_hub.show_state(_main.player)
	assert_true(_hub.get_card("echo").is_marked_done())
	assert_false(_hub.has_badge("echo"))
	assert_eq(_hub.get_shown_ids(), ["challenge", "well", "garden", "fishing", "race", "echo"])
	assert_eq(_hub.get_tab_button("daily").text, "Jour 3")


func test_events_not_built_yet_are_soon_cards() -> void:
	await _open()
	assert_string_contains(_hub.get_card_text("limited"),
			"Bientôt · %s" % tr("event.limited.teaser"))
	assert_string_contains(_hub.get_card_text("arena"), tr("event.arena.teaser"))
	assert_string_contains(_hub.get_card_text("balanced_titan"), "Après le chapitre 3 : 1/3")
	assert_true(_hub.get_card("balanced_titan").is_marked_locked())
	for id: String in ["balanced_titan", "seasonal_well", "limited", "arena"]:
		assert_true(_hub.get_card(id).disabled, id)
		assert_false(_hub.has_badge(id), id)


func test_a_locked_event_tells_its_condition_and_shows_a_silhouette() -> void:
	await _open(1, 0)
	assert_string_contains(_hub.get_card_text("echo"), "Rang de Conteur 10 : 1/10")
	assert_true(_hub.get_card("echo").is_marked_locked())
	assert_true(_hub.get_card("echo").get_portrait().is_silhouette())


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


func test_back_returns_to_the_same_tab() -> void:
	await _open()
	_hub.get_tab_button("weekly").pressed.emit()
	_hub.get_card("titan").pressed.emit()
	_back()
	assert_true(_hub.visible)
	assert_eq(_hub.get_tab(), "weekly")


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


func test_the_well_card_opens_the_well_and_back_returns_to_the_hub() -> void:
	await _open()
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
	var scroll: ScrollContainer = _hub.get_card("echo").get_parent().get_parent()
	assert_lte(scroll.get_global_rect().end.y,
			_main.get_nav_bar().get_global_rect().position.y)
	for period: String in EventBoard.PERIODS:
		_hub.get_tab_button(period).pressed.emit()
		await wait_process_frames(2)
		for id: String in _hub.get_shown_ids():
			var card := _hub.get_card(id)
			# The Jour tab has more cards than the screen holds: it scrolls.
			scroll.ensure_control_visible(card)
			await wait_process_frames(1)
			assert_true(screen.encloses(card.get_global_rect()), id)
			assert_true(card.get_global_rect().encloses(card.get_line().get_global_rect()), id)


func test_adventure_is_exactly_in_the_middle() -> void:
	await _open()
	var nav: NavBar = _main.get_nav_bar()
	assert_almost_eq(nav.get_tab_button("home").get_global_rect().get_center().x,
			_main.get_global_rect().get_center().x, 0.5)
	for tab: String in ["grimoire", "events", "shop"]:
		assert_almost_eq(nav.get_tab_button(tab).size.x, nav.get_tab_button("storyteller").size.x, 1.0, tab)


func test_the_tab_has_no_badge_without_a_complete_team() -> void:
	await _open(1, 1)
	assert_true(_main.get_nav_bar().has_badge("events"))
	var data: Dictionary = _main.player.to_dict()
	data["team"] = data["team"].slice(0, 4)
	_main.player = PlayerState.from_dict(data)
	_main.show_home()
	assert_false(_main.get_nav_bar().has_badge("events"), "same condition as the fight buttons")


func test_the_hunt_card_leads_to_its_level() -> void:
	await _open()
	_hub.get_tab_button("weekly").pressed.emit()
	var card := _hub.get_card("rare_hunt")
	assert_string_contains(_hub.get_card_text("rare_hunt"), "Chasse chromatique")
	var hunted := RareHunt.load_from(DataLoader.new()).monster_of(NOW)
	var campaign := Campaign.load_from(DataLoader.new())
	var place := RareHunt.place_of(hunted, campaign, _main.player)
	assert_eq(card.disabled, place["level_id"] == "")
	if place["level_id"] == "":
		assert_string_contains(_hub.get_card_text("rare_hunt"),
				tr(Campaign.region_key(place["region"],
				campaign.is_region_open(place["region"], _main.player))))
	# With the level open, a tap goes there.
	_hub.level_requested.emit(campaign.level_ids()[0])
	await wait_process_frames(2)
	var map: CampaignScreen = _main.get_campaign()
	assert_true(map.visible)
	assert_true(map.get_level_panel().visible)
