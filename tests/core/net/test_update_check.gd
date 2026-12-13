extends GutTest
## E9-9: a test build learns that a newer one is published.

const DIR := "user://test_update"
const VERSION_URL := "https://example.test/version.json"
const APK_URL := "https://example.test/mythlings.apk"
const BUILD := {"code": 41, "name": "0.1.0-41", "version_url": VERSION_URL}

var _requests: Array[Dictionary] = []
var _reply := {}


func before_each() -> void:
	_requests.clear()
	_reply = {"status": 0, "body": ""}
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _fetch(published: Variant = null) -> Dictionary:
	if published != null:
		_reply = {"status": 200, "body": published if published is String
				else JSON.stringify(published)}
	var transport := func(method: int, url: String, _headers: PackedStringArray,
			_body: String) -> Dictionary:
		_requests.append({"method": method, "url": url})
		return _reply
	return await UpdateCheck.new(BUILD, transport).fetch()


func test_the_published_version_is_read() -> void:
	var data := await _fetch({"code": 42, "name": "0.1.0-42", "apk_url": APK_URL})
	assert_eq(int(data["code"]), 42)
	assert_eq(_requests, [{"method": HTTPClient.METHOD_GET, "url": VERSION_URL}] as Array[Dictionary])


func test_no_network_a_server_error_or_a_bad_answer_is_nothing() -> void:
	assert_eq(await _fetch(), {})
	_reply = {"status": 404, "body": "Not Found"}
	assert_eq(await _fetch(), {})
	for bad: String in ["<html>", "[1]"]:
		assert_eq(await _fetch(bad), {}, bad)


func test_the_build_info_file() -> void:
	var path := DIR + "/build_info.json"
	assert_eq(UpdateCheck.load_build_info(path), {})
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(BUILD.merged({"commit": "abc"})))
	file.close()
	assert_eq(UpdateCheck.load_build_info(path), BUILD.merged({"engine": ""}))
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{\"code\": 3}")
	file.close()
	assert_eq(UpdateCheck.load_build_info(path), {}, "no address to ask")


## #667: a single failed try is not "offline".
func test_it_retries_with_backoff_before_giving_up() -> void:
	var replies := [{"status": 0, "body": ""}, {"status": 503, "body": ""},
			{"status": 200, "body": JSON.stringify({"code": 42})}]
	var waits: Array[float] = []
	var transport := func(_m: int, _u: String, _h: PackedStringArray, _b: String) -> Dictionary:
		return replies.pop_front()
	var check := UpdateCheck.new(BUILD, transport, func(seconds: float) -> void: waits.append(seconds))
	assert_eq(int((await check.fetch())["code"]), 42)
	assert_eq(waits, [2.0, 5.0] as Array[float])
	assert_eq(replies, [])


func test_every_try_failing_is_nothing() -> void:
	assert_eq(await _fetch(), {})
	assert_eq(_requests.size(), 1 + UpdateCheck.RETRY_DELAYS.size())


func test_the_first_try_can_be_delayed() -> void:
	var waits: Array[float] = []
	var transport := func(_m: int, _u: String, _h: PackedStringArray, _b: String) -> Dictionary:
		return {"status": 200, "body": "{}"}
	var check := UpdateCheck.new(BUILD, transport, func(seconds: float) -> void: waits.append(seconds))
	await check.fetch(UpdateCheck.RESUME_DELAY)
	assert_eq(waits[0], UpdateCheck.RESUME_DELAY)
