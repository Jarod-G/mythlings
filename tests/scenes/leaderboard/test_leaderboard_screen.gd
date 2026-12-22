extends GutTest
## E6-3: the leaderboard screen, opened from the Echo, Titan and Well tabs.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const DIR := "user://test_leaderboard_screen"

var _main: Control
var _online := true
var _rows: Array = []
var _mine: Variant = null
var _urls: Array[String] = []


func before_each() -> void:
	_online = true
	_urls.clear()
	_rows = [_row(1, "user-2", "Lune", 123456), _row(2, "user-1", null, 500)]
	_mine = _row(2, "user-1", null, 500).merged({"total": 2731})
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _row(rank: int, player: String, pseudo: Variant, score: int) -> Dictionary:
	return {"rank": rank, "player_id": player, "pseudo": pseudo, "score": score,
			"team_power": 12400, "attempts": 1, "team": null}


func _transport(_method: int, url: String, _headers: PackedStringArray,
		_body: String) -> Dictionary:
	if not _online:
		return {"status": 0, "body": ""}
	if url.contains("/auth/v1/"):
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 3600, "user": {"id": "user-1"}})}
	if url.ends_with("/rest/v1/players"):
		return {"status": 201, "body": ""}
	_urls.append(url)
	var data: Variant = _rows if url.contains("/leaderboard?") else _mine
	return {"status": 200, "body": JSON.stringify(data)}


func _open(online_game := true) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 40
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	if online_game:
		var clock := func() -> int: return NOW
		var account := PlayerAccount.new("http://server.test", "key", _transport,
				DIR + "/session.json", clock)
		_main.scores = ScoreService.new("http://server.test", "key", account, _transport,
				"0.1.0", DIR + "/queue.json", clock, DIR + "/cache.json")
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)


func _from(tab: String) -> LeaderboardScreen:
	_main.show_tab(tab)
	var source: Control = _main.get_boss() if tab == "echo" else _main.get_well()
	source.get_leaderboard_button().pressed.emit()
	await wait_process_frames(3)
	return _main.get_leaderboard()


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_periods_follow_the_game_day() -> void:
	var day := GameDay.of(NOW)
	assert_eq(LeaderboardScreen.period_of("well", NOW), "all")
	assert_eq(LeaderboardScreen.period_of("echo", NOW), day)
	assert_eq(LeaderboardScreen.period_of("titan_free", NOW), Titan.week_of(day))
	assert_eq(LeaderboardScreen.period_of("titan_balanced", NOW), Titan.week_of(day))


func test_the_echo_tab_opens_the_echo_top_and_my_rank() -> void:
	await _open()
	var screen := await _from("echo")
	assert_true(screen.visible)
	assert_eq(screen.get_mode(), "echo")
	var rows := screen.get_row_texts()
	assert_eq(rows.size(), 2)
	assert_string_contains(rows[0], "Lune")
	assert_string_contains(rows[0], "123.5k")
	assert_string_contains(rows[0], "12.4k")
	assert_string_contains(rows[1], tr("ui.leaderboard.anonymous"))
	assert_string_contains(screen.get_mine_text(), "2 / 2731")
	assert_string_contains(screen.get_mine_text(), "500")


func test_each_mode_asks_its_own_leaderboard() -> void:
	await _open()
	var screen := await _from("echo")
	for mode: String in LeaderboardScreen.MODES:
		_urls.clear()
		screen.get_mode_button(mode).pressed.emit()
		await wait_process_frames(2)
		assert_eq(screen.get_mode(), mode)
		assert_true(screen.get_mode_button(mode).button_pressed)
		if mode != "echo":
			assert_string_contains(" ".join(_urls), "mode=eq.%s&" % mode)


func test_the_well_shows_floors() -> void:
	_rows = [_row(1, "user-2", "Lune", 31)]
	await _open()
	var screen := await _from("well")
	assert_eq(screen.get_mode(), "well")
	assert_string_contains(screen.get_row_texts()[0], tr("ui.well.floor") % 31)


func test_without_a_score_it_says_so() -> void:
	_rows = []
	_mine = null
	await _open()
	var screen := await _from("echo")
	assert_eq(screen.get_status_text(), tr("ui.leaderboard.empty"))
	assert_eq(screen.get_mine_text(), tr("ui.leaderboard.unranked"))


func test_offline_without_cache_or_server() -> void:
	_online = false
	await _open()
	var screen := await _from("echo")
	assert_eq(screen.get_status_text(), tr("ui.leaderboard.unavailable"))
	assert_eq(screen.get_row_texts().size(), 0)
	assert_eq(screen.get_mine_text(), "")
	await _open(false)
	screen = await _from("echo")
	assert_eq(screen.get_status_text(), tr("ui.leaderboard.unavailable"))


func test_back_returns_to_the_tab_it_came_from() -> void:
	await _open()
	for tab: String in ["echo", "well"]:
		var screen := await _from(tab)
		var source: Control = _main.get_boss() if tab == "echo" else _main.get_well()
		assert_false(source.visible, tab)
		_back()
		assert_false(screen.visible, tab)
		assert_true(source.visible, tab)
		screen = await _from(tab)
		screen.get_back_button().pressed.emit()
		assert_true(source.visible, tab)
	await _from("echo")
	_main.get_nav_bar().get_tab_button("home").pressed.emit()
	assert_false(_main.get_leaderboard().visible)


func test_a_row_opens_the_profile_and_back_closes_it() -> void:
	await _open()
	var account := PlayerAccount.new("http://server.test", "key", _transport, DIR + "/session.json",
			func() -> int: return NOW)
	_main.public_profiles = PublicProfiles.new("http://server.test", "key", account, _transport)
	var screen: LeaderboardScreen = await _from("echo")
	_mine = {"pseudo": "Lune", "avatar": 0, "updated_at": null,
			"profile": {"rank": 7, "captured": 3, "title_id": "", "team": []}}
	await screen.open_player(0)
	var popup := screen.get_player_popup()
	assert_true(popup.visible)
	assert_eq(popup.get_name_text(), "Lune")
	assert_false(popup.get_edit_button().visible, "another's row")
	_back()
	assert_false(popup.visible)
	assert_true(screen.visible)
