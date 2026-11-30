extends GutTest
## E6-5: the Storyteller Rank sent for the reference rank, and the server values it relies on.

const DIR := "user://test_rank"
const NOW := 1796083200
const URL := "http://server.test"
const MIGRATION := "res://server/supabase/migrations/20261201000000_weekly.sql"

var _status := 204
var _sent: Array[Dictionary] = []


func before_each() -> void:
	_status = 204
	_sent.clear()
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _transport(method: int, url: String, _headers: PackedStringArray, body: String) -> Dictionary:
	if _status == 0:
		return {"status": 0, "body": ""}
	if url.contains("/auth/v1/"):
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 3600, "user": {"id": "user-1"}})}
	if method == HTTPClient.METHOD_POST:
		return {"status": 201, "body": ""}
	_sent.append({"url": url, "body": body})
	return {"status": _status, "body": ""}


func _report() -> RankReport:
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/session.json",
			func() -> int: return NOW)
	return RankReport.new(URL + "/", "anon-key", account, _transport)


func test_the_rank_goes_to_the_own_player_row() -> void:
	assert_true(await _report().send(7))
	assert_eq(_sent[0]["url"], URL + "/rest/v1/players?id=eq.user-1")
	assert_eq(_sent[0]["body"], JSON.stringify({"storyteller_rank": 7}))


func test_offline_or_refused_is_not_taken() -> void:
	_status = 0
	assert_false(await _report().send(7))
	_status = 400
	assert_false(await _report().send(7))


## The server copies the level cap values of the game's data.
func test_the_server_cap_rule_matches_the_balance_data() -> void:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var found := RegEx.create_from_string(r"'level_cap_rule', '(\{[^}]*\})'").search(sql)
	assert_not_null(found)
	var rule: Dictionary = JSON.parse_string(found.get_string(1))
	var leveling := Leveling.load_from(DataLoader.new())
	assert_eq(int(rule["start"]), leveling.level_cap(0))
	assert_eq(int(rule["start"] + rule["weekly_step"]), leveling.level_cap(1))
	assert_eq(int(rule["max"]), PlayerState.LEVEL_MAX)
