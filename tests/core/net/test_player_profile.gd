extends GutTest
## E6-12: the player name, kept on the phone and sent when online.

const DIR := "user://test_profile"
const PATH := DIR + "/profile.json"
const NOW := 1796083200
const URL := "http://server.test"
const PSEUDO_CHECK := "new row for relation \"players\" violates check constraint \"players_pseudo_check\""
const AVATAR_CHECK := "new row for relation \"players\" violates check constraint \"players_avatar_check\""

var _online := true
var _sent: Array[Dictionary] = []
var _replies: Array[Dictionary] = []


func before_each() -> void:
	_online = true
	_sent.clear()
	_replies.clear()
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _transport(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	if not _online:
		return {"status": 0, "body": ""}
	if url.contains("/auth/v1/"):
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 3600, "user": {"id": "user-1"}})}
	if method == HTTPClient.METHOD_POST:
		return {"status": 201, "body": ""}
	_sent.append({"method": method, "url": url, "headers": headers, "body": body})
	if _replies.is_empty():
		return {"status": 200, "body": "[{\"id\": \"user-1\"}]"}
	return _replies.pop_front()


func _profile(online_game := true) -> PlayerProfile:
	var rules := PseudoRules.load_from(DataLoader.new())
	if not online_game:
		return PlayerProfile.new(rules, PATH)
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/session.json",
			func() -> int: return NOW)
	return PlayerProfile.new(rules, PATH, account, URL + "/", "anon-key", _transport)


func test_a_new_player_has_a_default_name_that_stays() -> void:
	var first := _profile(false).pseudo()
	assert_not_null(RegEx.create_from_string(r"^Conteur-\d{4}$").search(first))
	assert_eq(_profile(false).pseudo(), first)


func test_the_default_name_is_sent_once() -> void:
	var profile := _profile()
	assert_true(await profile.send())
	assert_eq(_sent[0]["method"], HTTPClient.METHOD_PATCH)
	assert_eq(_sent[0]["url"], URL + "/rest/v1/players?id=eq.user-1")
	assert_has(Array(_sent[0]["headers"]), "Authorization: Bearer token")
	assert_has(Array(_sent[0]["headers"]), "Prefer: return=representation")
	assert_eq(JSON.parse_string(_sent[0]["body"]), {"pseudo": profile.pseudo(), "avatar": 0.0})
	await _profile().send()
	assert_eq(_sent.size(), 1)


func test_a_name_chosen_offline_leaves_later() -> void:
	_online = false
	var profile := _profile()
	assert_eq(profile.rename("  Lune  "), "")
	assert_false(await profile.send())
	_online = true
	var restarted := _profile()
	assert_eq(restarted.pseudo(), "Lune")
	assert_true(await restarted.send())
	assert_eq(JSON.parse_string(_sent[0]["body"]), {"pseudo": "Lune", "avatar": 0.0})


func test_a_bad_name_is_not_kept() -> void:
	var profile := _profile(false)
	var before := profile.pseudo()
	assert_eq(profile.rename("ab"), "length")
	assert_eq(profile.rename("connard"), "blocked")
	assert_eq(profile.pseudo(), before)


func test_without_the_profile_row_the_name_waits() -> void:
	_replies = [{"status": 200, "body": "[]"}, {"status": 500, "body": ""}]
	var profile := _profile()
	assert_false(await profile.send())
	assert_false(await profile.send())
	assert_true(await profile.send())
	assert_eq(_sent.size(), 3)


func test_a_refused_name_goes_back_to_the_last_accepted_one() -> void:
	var profile := _profile()
	profile.rename("Lune")
	await profile.send()
	profile.rename("Soleil")
	_replies = [{"status": 400, "body": JSON.stringify({"code": "23514", "message": PSEUDO_CHECK})}]
	watch_signals(profile)
	assert_false(await profile.send())
	assert_signal_emitted(profile, "refused")
	assert_eq(profile.pseudo(), "Lune")
	await profile.send()
	assert_eq(_sent.size(), 2, "nothing left to send")


func test_a_first_name_refused_gives_a_default_one() -> void:
	var profile := _profile()
	profile.rename("Lune")
	_replies = [{"status": 400, "body": JSON.stringify({"code": "23514", "message": PSEUDO_CHECK})}]
	await profile.send()
	assert_string_starts_with(profile.pseudo(), "Conteur-")
	await profile.send()
	assert_eq(_sent.size(), 2)


func test_the_offer_is_remembered() -> void:
	var profile := _profile(false)
	assert_false(profile.was_offered())
	profile.mark_offered()
	assert_true(_profile(false).was_offered())


func test_a_damaged_file_starts_again() -> void:
	FileAccess.open(PATH, FileAccess.WRITE).store_string("{\"pseudo\": 4")
	assert_string_starts_with(_profile(false).pseudo(), "Conteur-")


func test_an_avatar_chosen_offline_is_kept_and_leaves_later() -> void:
	await _profile().send()
	_online = false
	var profile := _profile()
	assert_true(profile.choose_avatar(2))
	assert_false(await profile.send())
	assert_eq(_profile().avatar(), 2, "saved on the phone")
	_online = true
	assert_true(await _profile().send())
	assert_eq(int(JSON.parse_string(_sent[-1]["body"])["avatar"]), 2)


func test_an_unknown_avatar_is_refused() -> void:
	var profile := _profile(false)
	for index: int in [-1, PlayerProfile.AVATARS]:
		assert_false(profile.choose_avatar(index), str(index))
	assert_eq(profile.avatar(), 0)


func test_a_file_without_avatar_keeps_its_name() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"pseudo": "Lune", "accepted": "Lune", "pending": false,
			"offered": true}))
	file.close()
	var profile := _profile(false)
	assert_eq(profile.pseudo(), "Lune")
	assert_eq(profile.avatar(), 0)


func _refusal(message: String) -> Dictionary:
	return {"status": 400, "body": JSON.stringify({"code": "23514", "message": message})}


## E6-30: an avatar refusal (the server does not know the index yet) is not a name refusal.
func test_a_refused_avatar_keeps_the_name_and_goes_back_without_a_popup() -> void:
	var profile := _profile()
	profile.rename("Lune")
	await profile.send()
	assert_true(profile.choose_avatar(5))
	_replies = [_refusal(AVATAR_CHECK)]
	watch_signals(profile)
	await profile.send()
	assert_signal_not_emitted(profile, "refused")
	assert_eq(profile.pseudo(), "Lune")
	assert_eq(profile.avatar(), 0, "back to the last avatar the server took")
	assert_true(await profile.send(), "nothing left to send")
	assert_eq(_sent.size(), 2)


func test_a_refused_avatar_with_a_name_still_pending_sends_the_name_next() -> void:
	var profile := _profile()
	profile.rename("Lune")
	profile.choose_avatar(5)
	_replies = [_refusal(AVATAR_CHECK)]
	await profile.send()
	assert_eq(profile.pseudo(), "Lune", "the name is kept")
	assert_true(await profile.send())
	assert_eq(JSON.parse_string(_sent[-1]["body"]), {"pseudo": "Lune", "avatar": 0.0})


func test_the_blocklist_trigger_is_a_name_refusal() -> void:
	var profile := _profile()
	profile.rename("Lune")
	await profile.send()
	profile.rename("Soleil")
	_replies = [_refusal("pseudo not allowed")]
	watch_signals(profile)
	await profile.send()
	assert_signal_emitted(profile, "refused")
	assert_eq(profile.pseudo(), "Lune")


func test_another_check_violation_is_neither_and_keeps_the_name_pending() -> void:
	var profile := _profile()
	profile.rename("Lune")
	_replies = [_refusal("some other check")]
	watch_signals(profile)
	assert_false(await profile.send())
	assert_signal_not_emitted(profile, "refused")
	assert_eq(profile.pseudo(), "Lune")


func test_the_popup_never_reopens_for_the_same_refused_name_in_a_session() -> void:
	var profile := _profile()
	profile.rename("Lune")
	await profile.send()
	watch_signals(profile)
	for i in 3:
		profile.rename("Soleil")
		_replies = [_refusal(PSEUDO_CHECK)]
		await profile.send()
	assert_signal_emit_count(profile, "refused", 1)
