extends GutTest
## E6-41, #558: the Arena screens, against a fake server.

const MAIN := "res://scenes/main.tscn"
const URL := "http://server.test"
const DIR := "user://test_arena_screen"
const NOW := 1796083200
const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
		["moss_toad", 1, 0], ["tupilaq", 1, 1]]

var _main: Control
var _state: PlayerState
var _answers := {}
var _calls: Array[String] = []


func before_each() -> void:
	_calls.clear()
	_answers = {"arena_me": {"rating": 1320, "rank": 12, "wins": 4, "losses": 2, "fights_left": 3,
			"season_results": []}, "arena_defense_set": {}, "arena_ack_season": {}}
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
	var data := PlayerState.new_game(NOW).to_dict()
	for unit: Array in TEAM:
		data["monsters"][unit[0]] = {"level": 20, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	_state = PlayerState.from_dict(data)
	_state.set_team(_team(), NOW)


func after_all() -> void:
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
	DirAccess.remove_absolute(DIR)


func _team() -> Array:
	return TEAM.map(func(u: Array) -> Dictionary:
		return {"monster_id": u[0], "row": u[1], "col": u[2]})


func _transport(_method: int, url: String, _headers: PackedStringArray, _body: String) -> Dictionary:
	if url.contains("/auth/v1/"):
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 999999, "user": {"id": "user-1"}})}
	if url.contains("/players"):
		return {"status": 201, "body": ""}
	_calls.append(url.get_file())
	if not _answers.has(url.get_file()):
		return {"status": 404, "body": "{}"}
	var body := {"status": "ok"}
	body.merge(_answers[url.get_file()], true)
	return {"status": 200, "body": JSON.stringify(body)}


func _open() -> ArenaScreen:
	var clock := func() -> int: return NOW
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/account.json", clock)
	var api := ArenaApi.new(URL, "anon-key", account, _transport, "1.2.3", "", clock)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = clock
	_main.quit_app = func() -> void: pass
	_main.arena_session = ArenaSession.new(Arena.load_from(DataLoader.new()), api,
			DIR + "/session.json", clock)
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.show_tab("arena")
	await wait_process_frames(3)
	return _main.get_arena()


func _offers() -> void:
	var arena := Arena.load_from(DataLoader.new())
	var units := arena.units_of(_state, _team())
	_answers["arena_opponents"] = {"opponents": [{"fight_id": "f1", "pseudo": "Lune", "avatar": 1,
			"rating": 1340, "team_power": 4380, "defense": units, "storyteller": {},
			"c1_version": 6}]}
	_answers["arena_start"] = {"seed": 5, "defense": units}
	_answers["arena_submit"] = {"delta": 12, "rating": 1332, "reward": 2}


func test_a_server_without_the_arena_says_it_is_not_open() -> void:
	_answers.clear()
	var screen := await _open()
	assert_eq(screen.find_children("*", "EmptyState", true, false).size(), 1)
	assert_eq(screen.get_primary_button().text, "Réessayer")


func test_the_standing_then_the_defense_to_confirm() -> void:
	var screen := await _open()
	var texts := " | ".join(screen.get_texts())
	assert_string_contains(texts, "Or | ")
	assert_string_contains(texts, "Platine à 1500")
	assert_string_contains(texts, "Récompense du mois")
	assert_string_contains(texts, "Cote 1320")
	assert_eq(screen.get_primary_button().text, "Valider ma défense")
	screen.get_primary_button().pressed.emit()
	await wait_process_frames(3)
	assert_eq(_state.get_arena_defense().size(), 5)
	assert_has(_calls, "arena_defense_set")
	assert_eq(screen.get_primary_button().text, "Combattre")


func test_a_fight_from_the_opponents_to_the_result() -> void:
	_offers()
	_state.set_arena_defense(_team(), NOW)
	var screen := await _open()
	screen.get_primary_button().pressed.emit()
	await wait_process_frames(3)
	assert_eq(screen.get_page(), "opponents")
	assert_string_contains(" | ".join(screen.get_texts()), "+13")
	screen.get_buttons("Challenge")[0].pressed.emit()
	await wait_process_frames(2)
	_main.get_placement().confirm()
	await wait_process_frames(3)
	assert_has(_calls, "arena_submit")
	assert_eq(_state.get_currency("mist_shards"), 2)
	assert_eq(_main.get_fight().get_result_screen().get_goal_text(), "Cote 1332 (+12)")


func test_a_monster_of_a_misted_region_is_a_silhouette() -> void:
	var screen := await _open()
	assert_false(screen.is_misted("ember_fox"), "owned")
	assert_true(screen.is_misted("aurora_spirit"))


func test_a_new_grade_is_shown_once() -> void:
	var screen := await _open()
	assert_null(screen.find_child("NewGrade", true, false), "the first grade seen is not news")
	_answers["arena_me"]["rating"] = 1520
	await _main.arena_session._api.me(true)
	await screen.show_state(_state)
	assert_not_null(screen.find_child("NewGrade", true, false))


func test_every_grade_fits_the_screen() -> void:
	var screen := await _open()
	for grade: String in ["bronze", "silver", "gold", "platinum", "diamond", "mythic"]:
		screen._celebrate(grade)
		var shade: Control = screen.find_child("NewGrade", true, false)
		for label: Label in shade.find_children("*", "Label", true, false):
			assert_lte(label.get_combined_minimum_size().x, 360.0, label.text)
		shade.free()


func test_the_ranking_fits_the_screen() -> void:
	var rows := []
	for i in 3:
		rows.append({"rank": i + 1, "pseudo": "Un très long pseudo de Conteur %d" % i, "avatar": 0,
				"rating": 1900 - i * 300, "player_id": str(i)})
	_answers["arena_leaderboard"] = {"rows": rows, "me": {"rank": 140, "pseudo": "Moi",
			"avatar": 0, "rating": 1000}, "total": 140}
	var screen := await _open()
	screen.show_page("ranking")
	await wait_process_frames(3)
	var mine := screen.get_my_row()
	assert_not_null(mine)
	assert_true(screen.get_global_rect().encloses(mine.get_global_rect()), "my row is in sight")
	var bounds := screen.get_global_rect()
	for card: Control in screen.find_children("*", "PanelContainer", true, false):
		assert_true(card.get_global_rect().end.x <= bounds.end.x, str(card.get_global_rect()))
