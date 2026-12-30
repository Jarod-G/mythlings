extends GutTest
## E14-10: the cloud copy of the save, against a fake `saves` table.

const DIR := "user://test_cloud"
const URL := "http://server.test"
const NOW := 1796083200

var _now := NOW
var _online := true
## The server's row, {} when there is none.
var _row := {}
var _stamp := 0
var _writes: Array[String] = []
var _state: PlayerState


func before_each() -> void:
	_now = NOW
	_online = true
	_row = {}
	_stamp = 0
	_writes.clear()
	_state = PlayerState.new_game(NOW)
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _server_write(data: Dictionary) -> void:
	_stamp += 1
	_row = {"data": data, "updated_at": "2026-12-11T10:00:%02d+00:00" % _stamp}


func _transport(method: int, url: String, _headers: PackedStringArray, body: String) -> Dictionary:
	if not _online:
		return {"status": 0, "body": ""}
	if url.contains("/auth/v1/"):
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 999999, "user": {"id": "user-1"}})}
	if url.contains("/rest/v1/players"):
		return {"status": 201, "body": ""}
	if method == HTTPClient.METHOD_GET:
		return {"status": 200, "body": JSON.stringify([] if _row.is_empty() else [_row])}
	if method == HTTPClient.METHOD_POST:
		if not _row.is_empty():
			return {"status": 409, "body": "{}"}
	elif not url.ends_with("updated_at=eq." + str(_row.get("updated_at", "")).uri_encode()):
		return {"status": 200, "body": "[]"}
	_writes.append("POST" if method == HTTPClient.METHOD_POST else "PATCH")
	_server_write(JSON.parse_string(body)["data"])
	return {"status": 200, "body": JSON.stringify([{"updated_at": _row["updated_at"]}])}


func _cloud() -> CloudSave:
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/session.json",
			func() -> int: return _now)
	return CloudSave.new(URL, "anon-key", account, _transport,
			func() -> Dictionary: return _state.to_dict(), "test", DIR + "/cloud.json",
			func() -> int: return _now)


func test_a_first_save_is_inserted() -> void:
	var cloud := _cloud()
	await cloud.sync()
	assert_eq(_writes, ["POST"] as Array[String])
	assert_false(cloud.is_pending())


func test_uploads_wait_between_each_other_unless_paused() -> void:
	var cloud := _cloud()
	await cloud.sync()
	cloud.mark_changed()
	_now += 5
	await cloud.sync()
	assert_eq(_writes.size(), 1, "too soon")
	await cloud.sync(true)
	assert_eq(_writes, ["POST", "PATCH"] as Array[String])
	cloud.mark_changed()
	_now += CloudSave.MIN_UPLOAD_SECONDS
	await cloud.sync()
	assert_eq(_writes.size(), 3)


func test_offline_changes_leave_after_a_restart() -> void:
	await _cloud().sync()
	_online = false
	var cloud := _cloud()
	cloud.mark_changed()
	await cloud.sync(true)
	assert_true(cloud.is_pending())
	_online = true
	var next := _cloud()
	assert_true(next.is_pending())
	await next.sync()
	assert_eq(_writes, ["POST", "PATCH"] as Array[String])


func test_an_unknown_row_is_never_overwritten() -> void:
	_server_write(_state.to_dict())
	var cloud := _cloud()
	watch_signals(cloud)
	await cloud.sync(true)
	await cloud.sync(true)
	assert_signal_emit_count(cloud, "conflict_found", 1)
	assert_eq(_writes.size(), 0)
	assert_eq(cloud.conflict()["monsters"], 0)
	assert_eq(cloud.conflict()["level"], _state.get_storyteller_rank())


func test_a_row_written_elsewhere_meanwhile_is_a_conflict() -> void:
	var cloud := _cloud()
	await cloud.sync()
	_server_write(_state.to_dict())
	cloud.mark_changed()
	await cloud.sync(true)
	assert_false(cloud.conflict().is_empty())
	assert_eq(_writes.size(), 1)


func test_keeping_the_phone_replaces_the_server_copy() -> void:
	_server_write(_state.to_dict())
	var cloud := _cloud()
	await cloud.sync()
	cloud.keep_local()
	await cloud.sync()
	assert_eq(_writes, ["PATCH"] as Array[String])
	assert_true(cloud.conflict().is_empty())


func test_taking_the_server_copy_is_remembered() -> void:
	_server_write(_state.to_dict())
	var cloud := _cloud()
	await cloud.sync()
	cloud.accept_cloud()
	var next := _cloud()
	await next.sync()
	assert_true(next.conflict().is_empty())
	assert_eq(_writes.size(), 0)


func test_a_copy_from_a_newer_game_is_left_alone() -> void:
	var data := _state.to_dict()
	data["version"] = PlayerState.VERSION + 1
	_server_write(data)
	var cloud := _cloud()
	await cloud.sync(true)
	assert_true(cloud.conflict().is_empty())
	assert_eq(_writes.size(), 0)


func test_a_save_over_the_cap_is_not_sent() -> void:
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/session.json",
			func() -> int: return _now)
	var cloud := CloudSave.new(URL, "anon-key", account, _transport,
			func() -> Dictionary: return {"version": 8, "pad": "a".repeat(CloudSave.MAX_BYTES)},
			"test", DIR + "/cloud.json")
	await cloud.sync(true)
	assert_eq(_writes.size(), 0)
	assert_true(cloud.is_pending())


func test_either_choice_keeps_the_outfits_of_both_saves() -> void:
	var server := PlayerState.new_game(NOW)
	server.add_outfit("druid", NOW)
	_server_write(server.to_dict())
	_state.add_outfit("skald", NOW)
	var cloud := _cloud()
	await cloud.sync(true)
	assert_eq(cloud.conflict()["state"].get_outfits(), ["night", "druid", "skald"])
	assert_eq(cloud.keep_local(), ["night", "druid", "skald"])


func test_a_loaded_save_with_merged_outfits_is_uploaded() -> void:
	_server_write(PlayerState.new_game(NOW).to_dict())
	_state.add_outfit("skald", NOW)
	var cloud := _cloud()
	await cloud.sync(true)
	cloud.accept_cloud()
	assert_true(cloud.is_pending())
