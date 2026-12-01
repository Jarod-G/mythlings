extends GutTest
## E11-9: the Événements tab: the Well, the Daily Echo and the Titan of the week.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _hub: BossHub
var _quits := 0


func before_each() -> void:
	_quits = 0


func _open(rank := 10, chapters := 1) -> void:
	# One game at a time: two homes alive would leave the frame rate capped.
	if is_instance_valid(_main):
		_main.get_parent().free()
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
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
	_hub = _main.get_boss_hub()
	await wait_process_frames(2)


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_two_cards_show_the_bosses_their_attempts_and_a_badge() -> void:
	await _open()
	assert_true(_hub.visible)
	var day := GameDay.of(NOW)
	var bosses := {"echo": Echo.load_from(DataLoader.new()).of_day(day)["boss_id"],
			"titan": Titan.load_from(DataLoader.new()).of_day(day)["boss_id"]}
	for boss: String in bosses:
		var text := _hub.get_card_text(boss)
		assert_string_contains(text, tr("ui.mode.%s" % boss))
		assert_string_contains(text, tr("monster.%s.name" % bosses[boss]))
		assert_string_contains(text, "3 / ")
		assert_true(_hub.has_badge(boss), boss)
		assert_false(_hub.get_card(boss).disabled, boss)
		assert_false(_hub.get_stage(boss).get_portrait().is_silhouette(), boss)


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
	assert_true(_hub.get_well_card().disabled)
	assert_string_contains(_hub.get_well_text(), "Rang de Conteur 5 : 1/5")
	assert_string_contains(_hub.get_card_text("echo"), "Rang de Conteur 10 : 1/10")
	assert_string_contains(_hub.get_card_text("titan"), "Après le chapitre 1 : 0/1")


func test_the_well_card_shows_the_floor_and_back_returns_to_the_hub() -> void:
	await _open()
	assert_string_contains(_hub.get_well_text(), "Étage 1")
	_hub.get_well_card().pressed.emit()
	assert_true(_main.get_well().visible)
	assert_false(_hub.visible)
	assert_eq(_main.get_nav_bar().get_current(), "events")
	_back()
	assert_true(_hub.visible)
	_hub.get_well_card().pressed.emit()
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
	var previous: Rect2 = _hub.get_well_card().get_global_rect()
	assert_true(screen.encloses(previous))
	for boss: String in ["echo", "titan"]:
		var rect := _hub.get_card(boss).get_global_rect()
		assert_gte(rect.size.y, 160.0)
		assert_gte(rect.position.y - previous.end.y, 8.0)
		previous = rect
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
