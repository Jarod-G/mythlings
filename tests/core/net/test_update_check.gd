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


func _check(published: Variant = null) -> Dictionary:
	if published != null:
		_reply = {"status": 200, "body": published if published is String
				else JSON.stringify(published)}
	var transport := func(method: int, url: String, _headers: PackedStringArray,
			_body: String) -> Dictionary:
		_requests.append({"method": method, "url": url})
		return _reply
	return await UpdateCheck.new(BUILD, transport).check()


func _published(code: Variant, url := APK_URL) -> Dictionary:
	return {"code": code, "name": "0.1.0-%s" % code, "apk_url": url, "commit": "abc"}


func test_a_higher_code_is_an_update() -> void:
	var update := await _check(_published(42))
	assert_eq(update, {"code": 42, "name": "0.1.0-42", "apk_url": APK_URL})
	assert_eq(_requests, [{"method": HTTPClient.METHOD_GET, "url": VERSION_URL}] as Array[Dictionary])


func test_the_same_or_an_older_code_is_not() -> void:
	assert_eq(await _check(_published(41)), {})
	assert_eq(await _check(_published(7)), {})


func test_no_network_or_a_server_error_is_silent() -> void:
	assert_eq(await _check(), {})
	_reply = {"status": 404, "body": "Not Found"}
	assert_eq(await _check(), {})


func test_a_bad_answer_is_ignored() -> void:
	for bad: Variant in ["<html>", "[1]", {}, _published("50"), _published(42.5),
			_published(42, ""), _published(42, "http://example.test/a.apk"),
			_published(42, "file:///etc/passwd")]:
		assert_eq(await _check(bad), {}, str(bad))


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
