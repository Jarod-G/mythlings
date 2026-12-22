extends GutTest
## E6-43: the public profile sent and read, against a fake server.

const DIR := "user://test_public_profile"
const URL := "http://server.test"

var _now := 1000
var _sent: Array[String] = []
var _reads := 0
var _answer: Variant


func before_each() -> void:
	_now = 1000
	_sent.clear()
	_reads = 0
	_answer = {"pseudo": "Lune", "avatar": 2, "updated_at": "x", "profile": {"rank": 12,
			"captured": 34, "title_id": "", "team": [{"id": "ember_fox", "level": 20, "stars": 2}]}}
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _transport(method: int, url: String, _headers: PackedStringArray, body: String) -> Dictionary:
	if url.contains("/auth/v1/"):
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 99999, "user": {"id": "user-1"}})}
	if method == HTTPClient.METHOD_PATCH:
		_sent.append(body)
		return {"status": 200, "body": "[{\"id\":\"user-1\"}]"}
	if url.contains("player_public"):
		_reads += 1
		return {"status": 200, "body": JSON.stringify(_answer)}
	return {"status": 201, "body": ""}


func _profiles() -> PublicProfiles:
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/session.json",
			func() -> int: return _now)
	return PublicProfiles.new(URL, "anon-key", account, _transport, DIR + "/sent.json",
			func() -> int: return _now)


func test_it_is_sent_only_when_it_changed() -> void:
	assert_true(await _profiles().publish({"rank": 1}))
	assert_true(await _profiles().publish({"rank": 1}))
	assert_eq(_sent.size(), 1, "remembered after a restart")
	await _profiles().publish({"rank": 2})
	assert_eq(_sent.size(), 2)


func test_a_read_is_kept_ten_minutes() -> void:
	var profiles := _profiles()
	var profile: Dictionary = await profiles.fetch("other")
	assert_eq(profile["pseudo"], "Lune")
	assert_eq(profile["team"], [{"id": "ember_fox", "level": 20, "stars": 2}])
	_now += PublicProfiles.CACHE_SECONDS - 1
	await profiles.fetch("other")
	assert_eq(_reads, 1)
	_now += 1
	await profiles.fetch("other")
	assert_eq(_reads, 2)


func test_bad_or_missing_data_is_not_trusted() -> void:
	_answer = null
	assert_false((await _profiles().fetch("a"))["ok"])
	_answer = {"pseudo": null, "avatar": "x", "profile": {"rank": -4, "team": [1, {"id": 2}]}}
	var profile: Dictionary = await _profiles().fetch("b")
	assert_eq([profile["pseudo"], profile["avatar"], profile["rank"], profile["team"]], ["", 0, 0, []])


func test_the_description_holds_the_snapshot_team() -> void:
	var state := PlayerState.new_game(0)
	state.grant_starter_team([{"monster_id": "ember_fox", "row": 0, "col": 0}], 0)
	state.record_profile_snapshot(PackedStringArray(["ember_fox"]), 10, 5)
	var data := PublicProfiles.describe(state)
	assert_eq(data["captured"], 1)
	assert_eq(data["team"], [{"id": "ember_fox", "level": 1, "stars": 0}])


func test_the_description_holds_the_look_and_the_worn_gear() -> void:
	var data := PublicProfiles.describe(PlayerState.new_game(0))
	assert_eq(data["storyteller"], {"look": "default", "worn": {}})
	var full := {}
	for slot: String in PlayerState.GEAR_SLOTS:
		full[slot] = {"model": "x".repeat(24), "rarity": "legendary", "plus": 10}
	data["storyteller"] = {"look": "starlit", "worn": full}
	assert_lt(JSON.stringify(data).to_utf8_buffer().size(), 1024)


func test_a_read_storyteller_drops_bad_slots() -> void:
	var clean := PublicProfiles._clean({"profile": {"storyteller": {"look": 4, "worn": {
			"hat": {"model": "duelist_hat", "rarity": "epic", "plus": 3.0},
			"robe": {"model": "a:b", "rarity": "epic", "plus": 0},
			"cape": {"model": "c", "rarity": "divine", "plus": 0},
			"boots": {"model": "d", "rarity": "rare", "plus": 11}, "ring": {}}}}})
	assert_eq(clean["storyteller"], {"look": "default", "equipped": {"hat": "duelist_hat:epic:3",
			"robe": null, "cape": null, "boots": null, "grimoire": null}})
	assert_eq(PublicProfiles._clean({"profile": {}})["storyteller"], {})
