extends GutTest
## E9-30: pack or APK, hash check, the pack loaded at boot and the offline grace.

const NOW := 1796083200
const PACK := "user://test_update_gate.pck"
const BUILD := {"code": 10, "engine": "4.7.2-a"}


func _remote(changes := {}) -> Dictionary:
	var remote := {"code": 11.0, "engine": "4.7.2-a", "pck_url": "https://x/g.pck",
			"pck_sha256": "a".repeat(64), "apk_url": "https://x/g.apk"}
	remote.merge(changes, true)
	return remote


func after_all() -> void:
	DirAccess.remove_absolute(PACK)


func test_nothing_newer_is_latest() -> void:
	for code: float in [10.0, 9.0]:
		assert_eq(UpdateGate.decide(BUILD, _remote({"code": code})), UpdateGate.LATEST)


func test_same_engine_takes_the_pack() -> void:
	assert_eq(UpdateGate.decide(BUILD, _remote()), UpdateGate.PCK)


func test_another_engine_or_an_unusable_pack_takes_the_apk() -> void:
	for changes: Dictionary in [{"engine": "4.8-a"}, {"engine": ""}, {"pck_url": "http://x/g.pck"},
			{"pck_sha256": "abc"}]:
		assert_eq(UpdateGate.decide(BUILD, _remote(changes)), UpdateGate.APK, str(changes))


func test_an_unusable_answer_is_unknown() -> void:
	assert_eq(UpdateGate.decide(BUILD, {}), UpdateGate.UNKNOWN)
	assert_eq(UpdateGate.decide(BUILD, _remote({"code": "11"})), UpdateGate.UNKNOWN)
	assert_eq(UpdateGate.decide(BUILD, _remote({"engine": "x", "apk_url": ""})), UpdateGate.UNKNOWN)


func test_a_pack_is_loaded_only_when_newer_made_for_this_engine_and_intact() -> void:
	var file := FileAccess.open(PACK, FileAccess.WRITE)
	file.store_string("pack")
	file.close()
	var sha := FileAccess.get_sha256(PACK)
	var meta := {"code": 11.0, "engine": "4.7.2-a", "sha256": sha.to_upper()}
	assert_true(UpdateGate.pck_usable(BUILD, meta, PACK))
	for changes: Dictionary in [{"code": 10.0}, {"engine": "4.8-a"}, {"sha256": "b".repeat(64)}]:
		var other := meta.duplicate()
		other.merge(changes, true)
		assert_false(UpdateGate.pck_usable(BUILD, other, PACK), str(changes))
	assert_false(UpdateGate.pck_usable(BUILD, meta, "user://missing.pck"))


func test_offline_play_lasts_a_day_for_the_confirmed_build() -> void:
	var record := UpdateGate.confirmed(10, NOW)
	assert_true(UpdateGate.offline_allowed(record, 10, NOW + UpdateGate.OFFLINE_SECONDS - 1))
	assert_false(UpdateGate.offline_allowed(record, 10, NOW + UpdateGate.OFFLINE_SECONDS))
	assert_false(UpdateGate.offline_allowed(record, 11, NOW), "another build")
	assert_false(UpdateGate.offline_allowed({}, 10, NOW), "never confirmed")


func test_a_clock_moved_back_ends_the_grace() -> void:
	var record := UpdateGate.confirmed(10, NOW)
	assert_false(UpdateGate.offline_allowed(record, 10, NOW - 1))
	record = UpdateGate.seen(record, NOW + 7200)
	assert_false(UpdateGate.offline_allowed(record, 10, NOW + 3600))
	assert_true(UpdateGate.offline_allowed(record, 10, NOW + 7200))
	assert_eq(UpdateGate.seen({}, NOW), {})


func test_the_verdict_of_a_launch() -> void:
	var build := {"code": 41, "engine": "e"}
	var apk := "https://example.test/a.apk"
	var latest := UpdateGate.verdict(build, {"code": 41}, {}, 1000)
	assert_eq(latest, {"action": UpdateGate.LATEST, "record": UpdateGate.confirmed(41, 1000)})
	var offline := UpdateGate.verdict(build, {}, latest["record"], 2000)
	assert_eq(offline["action"], UpdateGate.OFFLINE)
	assert_eq(offline["record"]["seen"], 2000)
	assert_eq(UpdateGate.verdict(build, {}, offline["record"], 1500)["action"], UpdateGate.BLOCKED,
			"clock moved back")
	assert_eq(UpdateGate.verdict(build, {"code": 42, "apk_url": apk}, latest["record"], 2000),
			{"action": UpdateGate.APK, "record": {}}, "outdated: no more grace")
	assert_eq(UpdateGate.verdict(build, {}, {}, 2000)["action"], UpdateGate.BLOCKED)
