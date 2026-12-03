extends GutTest
## E6-4: the game uses the server time and level cap, and never waits for them to start.

const MAIN := "res://scenes/main.tscn"
const PATH := "user://test_server_time.json"
const DEVICE := 1796083200
const SERVER := DEVICE + 3 * 3600
const ID := "ember_fox"

var _main: Control
var _state: PlayerState
var _online := true
var _asked := 0
var _server_time := SERVER


func before_each() -> void:
	_online = true
	_asked = 0
	_server_time = SERVER
	DirAccess.remove_absolute(PATH)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


func _server() -> ServerState:
	var transport := func(_method: int, _url: String, _headers: PackedStringArray,
			_body: String) -> Dictionary:
		_asked += 1
		if not _online:
			return {"status": 0, "body": ""}
		return {"status": 200, "body": JSON.stringify({"server_time": _server_time,
				"level_cap": 34, "reference_rank": 0})}
	return ServerState.new("http://server.test", "key", transport, PATH,
			func() -> int: return DEVICE)


## A player with one monster on expedition since the phone time.
func _open(with_server := true) -> void:
	var data := PlayerState.new_game(DEVICE).to_dict()
	data["storyteller"]["rank"] = 40
	data["monsters"][ID] = {"level": 30, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": DEVICE}
	_state = PlayerState.from_dict(data)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.quit_app = func() -> void: pass
	if with_server:
		_main.server = _server()
	else:
		_main.clock = func() -> int: return DEVICE
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func _resume() -> void:
	_main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await wait_process_frames(2)


func test_expeditions_are_offered_with_the_server_time() -> void:
	await _open()
	assert_eq(_asked, 1)
	assert_true(_main.get_expedition_popup().visible, "three server hours have passed")
	_main.collect_expeditions()
	assert_eq(_state.get_expeditions_last_collected_at(), SERVER)


func test_without_a_server_the_phone_clock_stays() -> void:
	await _open(false)
	assert_false(_main.get_expedition_popup().visible)


func test_offline_the_game_starts_with_the_last_known_time() -> void:
	_online = false
	await _open()
	assert_false(_main.get_expedition_popup().visible)
	assert_true(_main.is_home_shown())


func test_a_quick_resume_does_not_ask_again_but_a_forced_sync_does() -> void:
	_server_time = DEVICE
	await _open()
	assert_false(_main.get_expedition_popup().visible)
	_server_time = SERVER
	await _resume()
	assert_eq(_asked, 1, "answered less than five minutes ago (E14-3)")
	await _main.server.sync(true)
	assert_eq(_asked, 2)
	await _resume()
	assert_true(_main.get_expedition_popup().visible)


func test_dailies_use_the_server_day() -> void:
	_server_time = DEVICE + 3 * 86400
	await _open()
	assert_eq(_state.get_dailies()["day"], GameDay.of(_server_time))


func test_the_level_cap_comes_from_the_server() -> void:
	await _open()
	_main.collect_expeditions()
	_main.get_nav_bar().get_tab_button("grimoire").pressed.emit()
	var grimoire: GrimoireScreen = _main.get_grimoire()
	grimoire.get_cell(ID).pressed.emit()
	grimoire.get_sheet().get_tab_button("stats").pressed.emit()
	assert_string_contains(grimoire.get_upgrade_screen().get_level_text(), "34")
