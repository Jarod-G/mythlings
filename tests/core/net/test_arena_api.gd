extends GutTest
## E6-41: the Arena calls, against a fake server.

const DIR := "user://test_arena_api"
const URL := "http://server.test"

var _now := 1000
var _sent: Array[Dictionary] = []  # {url, body}
## path -> {status, body}; a missing path answers 404 as PostgREST does.
var _answers := {}
var _online := true


func before_each() -> void:
	_now = 1000
	_online = true
	_sent.clear()
	_answers.clear()
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _transport(_method: int, url: String, _headers: PackedStringArray, body: String) -> Dictionary:
	if not _online:
		return {"status": 0, "body": ""}
	if url.contains("/auth/v1/"):
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 99999, "user": {"id": "user-1"}})}
	if url.contains("/players"):
		return {"status": 201, "body": ""}
	_sent.append({"url": url, "body": JSON.parse_string(body)})
	var answer: Dictionary = _answers.get(url.get_file(),
			{"status": 404, "body": {"code": "PGRST202"}})
	return {"status": answer["status"], "body": JSON.stringify(answer["body"])}


func _api() -> ArenaApi:
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/session.json",
			func() -> int: return _now)
	return ArenaApi.new(URL, "anon-key", account, _transport, "1.2.3", DIR + "/pending.json",
			func() -> int: return _now)


func _serve(function: String, body: Dictionary, status := 200) -> void:
	var full := {"status": "ok"}
	full.merge(body, true)
	_answers[function] = {"status": status, "body": full}


func _result() -> Dictionary:
	return {"won": true, "team": [{"monster_id": "ember_fox", "level": 20}], "storyteller": {},
			"digest": "ab".repeat(32)}


func test_every_body_has_the_versions_and_me_is_cached() -> void:
	_serve("arena_me", {"rating": 1000, "fights_left": 5})
	var api := _api()
	var answer: Dictionary = await api.me()
	assert_true(answer["ok"])
	assert_eq(int(answer["data"]["rating"]), 1000)
	assert_eq(_sent[0]["url"], URL + "/rest/v1/rpc/arena_me")
	assert_eq(_sent[0]["body"], {"version": 1.0, "game_version": "1.2.3"})
	await api.me()
	assert_eq(_sent.size(), 1)
	_now += ArenaApi.CACHE_SECONDS
	await api.me()
	assert_eq(_sent.size(), 2)


func test_a_server_without_the_arena_is_unavailable_not_an_error() -> void:
	var answer: Dictionary = await _api().me()
	assert_eq(answer["error"], "unavailable")


func test_offline() -> void:
	_online = false
	assert_eq((await _api().opponents())["error"], "offline")


func test_a_refusal_keeps_its_error() -> void:
	_answers["arena_start"] = {"status": 409, "body": {"status": "rejected",
			"error": "limit_reached"}}
	assert_eq((await _api().start("f"))["error"], "limit_reached")
	_answers["arena_opponents"] = {"status": 429, "body": {"status": "error",
			"error": "rate_limited", "retry_after": 30}}
	assert_eq((await _api().opponents())["retry_after"], 30)


func test_the_defense_is_sent_with_the_c1_version() -> void:
	_serve("arena_defense_set", {})
	await _api().set_defense({"defense": [], "storyteller": {}, "team_power": 10})
	assert_eq(int(_sent[0]["body"]["c1_version"]), 6)
	assert_eq(int(_sent[0]["body"]["team_power"]), 10)


func test_a_result_not_sent_waits_on_disk_and_is_dropped_after_15_minutes() -> void:
	_serve("arena_start", {"seed": 4})
	var api := _api()
	await api.start("fight-1")
	_online = false
	_now += 100
	assert_eq((await api.submit("fight-1", _result()))["error"], "offline")
	_online = true
	_serve("arena_submit", {"delta": 12, "reward": 2})
	var later := _api()
	assert_true(later.has_pending(), "kept through a restart")
	var answer: Dictionary = await later.flush()
	assert_eq(int(answer["data"]["reward"]), 2)
	assert_eq(_sent[-1]["url"], URL + "/functions/v1/arena_submit")
	assert_eq(int(_sent[-1]["body"]["team"][0]["level"]), 20)
	assert_false(_sent[-1]["body"].has("storyteller"))
	assert_false(later.has_pending())
	_online = false
	await later.submit("fight-2", _result())
	_online = true
	_now += ArenaApi.FIGHT_SECONDS + 1
	var sent := _sent.size()
	assert_eq(await later.flush(), {})
	assert_eq(_sent.size(), sent)
	assert_false(later.has_pending())


func test_a_refused_result_is_not_sent_again() -> void:
	_answers["arena_submit"] = {"status": 409, "body": {"status": "rejected",
			"error": "fight_expired"}}
	var api := _api()
	assert_eq((await api.submit("fight-1", _result()))["error"], "fight_expired")
	assert_false(api.has_pending())
