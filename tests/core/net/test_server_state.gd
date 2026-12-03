extends GutTest
## E6-4: server time, level cap and reference rank, the last known values kept offline.

const DIR := "user://test_server_state"
const PATH := DIR + "/server.json"
const URL := "http://server.test"
const DEVICE := 1796083200

var _device := DEVICE
var _uptime := 0
var _requests: Array[Dictionary] = []
var _reply := {}


func before_each() -> void:
	_device = DEVICE
	_uptime = 0
	_requests.clear()
	_reply = _state(DEVICE + 7200, 34, 12)
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _state(time: Variant, cap: Variant, rank: Variant) -> Dictionary:
	return {"status": 200, "body": JSON.stringify({"server_time": time, "level_cap": cap,
			"reference_rank": rank})}


func _server() -> ServerState:
	var transport := func(method: int, url: String, headers: PackedStringArray,
			body: String) -> Dictionary:
		_requests.append({"method": method, "url": url, "headers": headers, "body": body})
		return _reply
	return ServerState.new(URL + "/", "anon-key", transport, PATH,
			func() -> int: return _device, func() -> int: return _uptime)


func test_before_any_answer_the_phone_clock_is_used() -> void:
	var server := _server()
	assert_eq(server.now(), DEVICE)
	assert_eq(server.level_cap(), 0)
	assert_eq(server.reference_rank(), 0)


func test_a_sync_reads_the_server_state() -> void:
	var server := _server()
	assert_true(await server.sync())
	assert_eq(_requests[0]["url"], URL + "/rest/v1/rpc/server_state")
	assert_eq(_requests[0]["method"], HTTPClient.METHOD_POST)
	assert_has(Array(_requests[0]["headers"]), "apikey: anon-key")
	assert_eq(server.now(), DEVICE + 7200)
	assert_eq(server.level_cap(), 34)
	assert_eq(server.reference_rank(), 12)


func test_the_time_runs_with_the_phone_clock_from_the_server_time() -> void:
	var server := _server()
	await server.sync()
	_device += 60
	assert_eq(server.now(), DEVICE + 7260)


func test_a_changed_phone_clock_is_corrected_by_the_next_sync() -> void:
	var server := _server()
	await server.sync()
	_device += 86400
	_reply = _state(DEVICE + 7300, 34, 12)
	await server.sync()
	assert_eq(server.now(), DEVICE + 7300)


func test_offline_keeps_the_last_values_even_after_a_restart() -> void:
	await _server().sync()
	_reply = {"status": 0, "body": ""}
	_device += 100
	var server := _server()
	assert_false(await server.sync())
	assert_eq(server.now(), DEVICE + 7300)
	assert_eq(server.level_cap(), 34)
	assert_eq(server.reference_rank(), 12)


func test_a_bad_answer_changes_nothing() -> void:
	var server := _server()
	await server.sync()
	for reply: Dictionary in [{"status": 500, "body": "{}"}, {"status": 200, "body": "nope"},
			{"status": 200, "body": "[1]"}, _state(null, 40, 1)]:
		_reply = reply
		assert_false(await server.sync(true), reply["body"])
	assert_eq(server.level_cap(), 34)


func test_a_missing_or_absurd_value_keeps_the_last_one() -> void:
	var server := _server()
	await server.sync()
	_reply = _state(DEVICE, 99, null)
	assert_true(await server.sync(true))
	assert_eq(server.level_cap(), 34)
	assert_eq(server.reference_rank(), 12)
	assert_eq(server.now(), DEVICE)


func test_a_damaged_file_is_ignored() -> void:
	FileAccess.open(PATH, FileAccess.WRITE).store_string("{\"offset\": \"x\"")
	assert_eq(_server().now(), DEVICE)


## E14-3: a resume within 5 minutes of an answer does not ask again; a launch, a later resume or a
## forced sync does.
func test_a_fresh_answer_is_not_asked_again_for_five_minutes() -> void:
	var server := _server()
	await server.sync()
	assert_eq(_requests.size(), 1)
	_device += ServerState.FRESH_SECONDS - 1
	_uptime += ServerState.FRESH_SECONDS - 1
	assert_true(await server.sync())
	assert_eq(_requests.size(), 1, "still fresh")
	_device += 1
	_uptime += 1
	await server.sync()
	assert_eq(_requests.size(), 2, "five minutes later")
	await server.sync(true)
	assert_eq(_requests.size(), 3, "forced")
	assert_eq(_requests.size(), 3)
	await _server().sync()
	assert_eq(_requests.size(), 4, "a new launch always asks")


func test_a_failed_sync_is_retried_at_once() -> void:
	var server := _server()
	_reply = {"status": 0, "body": ""}
	assert_false(await server.sync())
	assert_false(await server.sync())
	assert_eq(_requests.size(), 2)


func test_a_phone_clock_moved_in_between_asks_again() -> void:
	var server := _server()
	await server.sync()
	_device -= 60
	_uptime += 1
	await server.sync()
	assert_eq(_requests.size(), 2, "set back")
	_device += 200
	_uptime += 1
	await server.sync()
	assert_eq(_requests.size(), 3, "set forward within the five minutes")
