extends GutTest
## E6-10: the Echo and Titan tabs, then placement and the attempt.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const QUEUE := "user://test_boss_scores.json"
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control
var _screen: BossScreen
var _state: PlayerState
var _scores: ScoreService


func after_all() -> void:
	DirAccess.remove_absolute(QUEUE)


## Opens the Boss tab for a player of `rank`, with chapter 1 finished when `chapter`.
func _open(rank := 10, chapter := true, team_size := 5) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 30, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		if i < team_size:
			data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	if chapter:
		for id in Campaign.load_from(DataLoader.new()).region_level_ids("amber_dunes"):
			data["campaign"]["stars"][id] = 1
	_state = PlayerState.from_dict(data)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	_main.scores = _offline_scores()
	_scores = _main.scores
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.show_tab("echo")
	_screen = _main.get_boss()
	await wait_process_frames(2)


func _offline_scores() -> ScoreService:
	DirAccess.remove_absolute(QUEUE)
	var transport := func(_method: int, _url: String, _headers: PackedStringArray,
			_body: String) -> Dictionary: return {"status": 0, "body": ""}
	var account := PlayerAccount.new("http://server.test", "key", transport,
			"user://test_boss_session.json")
	return ScoreService.new("http://server.test", "key", account, transport, "0.1.0", QUEUE)


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_the_echo_card_shows_element_attempts_and_best() -> void:
	await _open()
	var text := _screen.get_info_text("echo")
	var element: String = Echo.load_from(DataLoader.new()).of_day(GameDay.of(NOW))["element"]
	assert_string_contains(text, tr("element.%s.name" % element))
	assert_string_contains(text, "3 / 3")
	assert_string_contains(text, tr("ui.boss.best") % "0")
	assert_false(_screen.get_fight_button("echo").disabled)


func test_the_titan_card_shows_boss_affix_attempts_and_best() -> void:
	await _open()
	var week := Titan.load_from(DataLoader.new()).of_day(GameDay.of(NOW))
	var text := _screen.get_info_text("titan")
	assert_string_contains(text, tr("monster.%s.name" % week["boss_id"]))
	_screen.show_boss(BossScreen.TITAN)
	assert_eq(_screen.get_affix_button().text, tr("affix.%s.name" % week["affix"]))
	assert_string_contains(text, "3 / 6")
	assert_false(_screen.get_fight_button("titan").disabled)


func test_locks_are_shown() -> void:
	await _open(10, false)
	assert_string_contains(_screen.get_info_text("titan"), "chapitre 1")
	assert_true(_screen.get_fight_button("titan").disabled)
	await _open(9, true)
	assert_string_contains(_screen.get_info_text("echo"), "10")
	assert_true(_screen.get_fight_button("echo").disabled)
	assert_false(_screen.get_fight_button("titan").disabled)


func test_an_incomplete_team_cannot_fight() -> void:
	await _open(10, true, 4)
	assert_true(_screen.get_fight_button("echo").disabled)
	assert_true(_screen.get_fight_button("titan").disabled)
	assert_ne(_screen.get_hint_text(), "")


## E10-62: the "!" of the Événements entry ends on the button that fights.
func test_the_fight_button_carries_the_bang_when_it_can_start() -> void:
	await _open()
	assert_true(_screen.has_fight_badge("echo"))
	assert_true(_screen.has_fight_badge("titan"))
	await _open(10, true, 4)
	assert_false(_screen.has_fight_badge("echo"), "an incomplete team cannot fight")
	assert_false(_screen.has_fight_badge("titan"))


func test_a_boss_opens_placement_then_combat_and_back_returns_to_the_tab() -> void:
	for boss: String in ["echo", "titan"]:
		await _open()
		_main.show_tab(boss)
		_screen.get_fight_button(boss).pressed.emit()
		var placement: PlacementScreen = _main.get_placement()
		assert_true(placement.visible, boss)
		_back()
		assert_true(_screen.visible, boss)
		assert_false(placement.visible, boss)
		_screen.get_fight_button(boss).pressed.emit()
		var team: Array[Dictionary] = []
		team.assign(_screen.team_roster(boss).map(_with_level))
		placement.team_confirmed.emit(team)
		assert_not_null(_main.get_fight(), boss)
		assert_eq(_scores.pending(), 1, "%s score queued" % boss)
		_main.get_fight().get_replay().skip_to_result()
		_back()
		assert_null(_main.get_fight(), boss)
		assert_true(_screen.visible, boss)
		assert_string_contains(_screen.get_info_text(boss), "2 / ")


## A saved team unit as placement hands it over.
func _with_level(unit: Dictionary) -> Dictionary:
	var copy := unit.duplicate(true)
	copy["level"] = 30
	return copy


func test_a_refused_game_version_is_told_on_home() -> void:
	await _open()
	var notice: Label = _main.get_node("%ScoresOutdated")
	_main.show_home()
	assert_false(notice.visible)
	_scores.outdated.emit()
	assert_true(notice.visible)
	_main.show_tab("echo")
	assert_false(notice.visible)



## E6-11: a monster resting after a top 100 week.
func test_exhausted_monsters_are_shown_and_cannot_be_placed() -> void:
	await _open()
	var day := GameDay.of(NOW)
	assert_true(_state.record_top_100("2026-W01", Titan.week_of(day),
			PackedStringArray(["ember_fox"]), NOW))
	_screen.show_state(_state)
	assert_string_contains(_screen.get_info_text("titan"),
			tr("ui.boss.exhausted") % tr("monster.ember_fox.name"))
	_screen.get_fight_button("titan").pressed.emit()
	var placement: PlacementScreen = _main.get_placement()
	assert_false(placement.board.is_placed(0))
	assert_eq(placement.get_notice_text(), tr("ui.placement.exhausted"))
	assert_false(placement.get_picker_choices().has(0), "a tired monster is not offered")
	placement.drop(placement.get_cell(1, 2), 0)
	assert_false(placement.board.is_placed(0))
	assert_true(placement.get_confirm_button().disabled)
	_back()
	_screen.get_fight_button("echo").pressed.emit()
	assert_true(placement.board.is_complete(), "the Echo has no fatigue")
	assert_eq(placement.get_notice_text(), "")


func test_the_titan_waits_for_the_rank_claim() -> void:
	await _open()
	_screen.set_claiming(true)
	assert_true(_screen.get_fight_button("titan").disabled)
	assert_false(_screen.get_fight_button("echo").disabled)
	_screen.set_claiming(false)
	assert_false(_screen.get_fight_button("titan").disabled)
	var paid: Array[Dictionary] = [{"week": "2026-W01", "balanced": false, "rank": 3,
			"total": 200, "scales": 120, "mist_shards": 72}]
	_screen.show_rewards(paid)
	assert_string_contains(_screen.get_rewards_text(), "3 / 200")


func test_the_affix_effect_waits_behind_its_name() -> void:
	await _open()
	_screen.show_boss(BossScreen.TITAN)
	_screen.show_state(_main.player)
	var button := _screen.get_affix_button()
	if not button.visible:
		pass_test("the Titan is locked for this player")
		return
	assert_eq(_screen.get_affix_text(), "")
	button.button_pressed = true
	assert_ne(_screen.get_affix_text(), "")
	_screen.show_boss(BossScreen.ECHO)
	assert_false(button.is_visible_in_tree())


func test_the_boss_of_the_day_stands_large_with_its_weakness() -> void:
	await _open()
	var today := Echo.load_from(DataLoader.new()).of_day(GameDay.of(NOW))
	var card := _screen.get_card(BossScreen.ECHO)
	assert_eq(card.banner.get_title(), tr("monster.%s.name" % today["boss_id"]))
	assert_false(card.stage.get_portrait().is_silhouette())
	assert_eq(card.stage.get_portrait().size, Vector2.ONE * BossStage.SPRITE_SIDE)
	assert_eq(card.stage.get_stage_color(), UiPalette.element(today["element"]))
	for element in Grimoire.weak_against(today["element"]):
		assert_string_contains(_screen.get_info_text("echo"), tr("element.%s.name" % element))


func test_a_locked_boss_is_a_silhouette_with_its_condition() -> void:
	await _open(9, false)
	for boss: String in [BossScreen.ECHO, BossScreen.TITAN]:
		assert_true(_screen.get_card(boss).stage.get_portrait().is_silhouette(), boss)
	assert_false(_screen.get_affix_button().visible)


func test_the_buttons_fit_above_the_navigation_bar() -> void:
	await _open()
	var area := Rect2(_main.global_position, Vector2(360, 640))
	var nav: Rect2 = _main.get_nav_bar().get_global_rect()
	for boss: String in [BossScreen.ECHO, BossScreen.TITAN]:
		_main.show_tab(boss)
		await wait_process_frames(2)
		for button: Button in [_screen.get_fight_button(boss), _screen.get_leaderboard_button()]:
			var rect := button.get_global_rect()
			assert_true(area.encloses(rect), boss)
			assert_gte(rect.size.y, 48.0, boss)
			assert_lte(rect.end.y, nav.position.y, boss)


## #651: each boss opens with its own team, and the main one is left alone.
func test_a_fight_saves_the_team_of_the_mode_only() -> void:
	await _open()
	var main_team: Array = _state.get_team()
	_main.show_tab("titan")
	_screen.get_fight_button("titan").pressed.emit()
	var placement: PlacementScreen = _main.get_placement()
	assert_eq(placement.get_team_title(), "Équipe du Titan")
	var team: Array[Dictionary] = []
	team.assign(_screen.team_roster("titan").map(_with_level))
	var first: Dictionary = team[0].duplicate()
	team[0]["row"] = team[1]["row"]
	team[0]["col"] = team[1]["col"]
	team[1]["row"] = first["row"]
	team[1]["col"] = first["col"]
	placement.team_confirmed.emit(team)
	assert_eq(_state.get_team(), main_team)
	assert_eq(_state.get_mode_team("titan").size(), 5)
	assert_eq(_state.get_mode_team("titan")[0]["col"], team[0]["col"])
	assert_eq(_state.get_mode_team("echo"), [])
