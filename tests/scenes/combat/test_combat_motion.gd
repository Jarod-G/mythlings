extends GutTest
## E8-7: monsters lunge, recoil, wind up and react to heals and shields in the replay.

const SCENE := "res://scenes/combat/combat_replay.tscn"
const LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"

var _replay: CombatReplay


func before_each() -> void:
	_replay = load(SCENE).instantiate()
	add_child_autofree(_replay)
	await wait_process_frames(2)


func _log() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH))


func _start() -> void:
	_replay.setup(_log(), {}, true)
	_replay.playing = false  # the test moves time itself
	await wait_process_frames(2)


func _body(uid: String) -> Control:
	return _replay.get_unit_view(uid).placeholder.get_node("Body")


## Plays one event on the views, as the replay does when it reaches it.
func _play(events: Array[Dictionary]) -> void:
	_replay._show_events(events, true)


func _ref(uid: String) -> Dictionary:
	return {"uid": uid}


func _event(type: String, actor: String, target: String, extra := {}) -> Dictionary:
	var event := {"type": type, "actor": _ref(actor), "targets": [_ref(target)]}
	event.merge(extra)
	return event


func test_an_attacker_lunges_toward_its_target_and_back() -> void:
	await _start()
	_play([_event("action", "p0", "e0")])
	await wait_seconds(UnitMotion.LUNGE_OUT_SECONDS)
	var offset := _body("p0").offset_transform_position
	var toward := _body("e0").global_position - _body("p0").global_position
	assert_gt(offset.dot(toward.normalized()), 2.0)
	await wait_seconds(UnitMotion.LUNGE_BACK_SECONDS + 0.1)
	assert_eq(_body("p0").offset_transform_position, Vector2.ZERO)


func test_a_hit_target_shakes() -> void:
	await _start()
	_play([_event("damage", "e0", "p0", {"amount": 5})])
	await wait_seconds(UnitMotion.SHAKE_SECONDS)
	assert_ne(_body("p0").offset_transform_position.x, 0.0)
	assert_eq(_replay.get_unit_view("p0").get_effects().flash > 0.0, true)


func test_an_ultimate_winds_up_before_its_effect() -> void:
	await _start()
	_play([_event("ultimate", "p0", "e0"),
			_event("damage", "p0", "e0", {"amount": 5, "cause": "ultimate"})])
	await wait_seconds(UnitMotion.WIND_UP_SECONDS / 2.0)
	assert_gt(_body("p0").offset_transform_scale.x, 1.1)
	assert_eq(_body("e0").offset_transform_position, Vector2.ZERO, "not hit yet")
	assert_eq(_replay.get_unit_view("e0").get_effects().flash, 0.0)
	await wait_seconds(UltimateMoment.LANDS - UnitMotion.WIND_UP_SECONDS / 2.0
			+ UnitMotion.SHAKE_SECONDS)
	assert_ne(_body("e0").offset_transform_position, Vector2.ZERO)


func test_heal_and_shield_show_on_the_receiver() -> void:
	await _start()
	_play([_event("heal", "p3", "p0", {"amount": 5}), _event("shield", "p3", "p1", {"amount": 5})])
	await wait_seconds(UnitMotion.CUE_SECONDS / 3.0)
	assert_lt(_body("p0").offset_transform_position.y, 0.0, "a heal hops")
	assert_gt(_body("p1").offset_transform_scale.x, 1.0, "a shield swells")
	assert_ne(_body("p0").modulate, Color.WHITE)
	await wait_seconds(UnitMotion.CUE_SECONDS)
	assert_eq(_body("p0").modulate, Color.WHITE)
	assert_eq(_body("p1").offset_transform_scale, Vector2.ONE)


func test_moves_follow_the_replay_speed() -> void:
	await _start()
	_replay.cycle_speed()
	_play([_event("ultimate", "p0", "e0")])
	await wait_seconds(UnitMotion.WIND_UP_SECONDS / 2.0 + 0.1)
	assert_eq(_body("p0").offset_transform_scale, Vector2.ONE)


func test_skip_leaves_every_monster_at_rest() -> void:
	await _start()
	_play([_event("ultimate", "p0", "e0"), _event("action", "p1", "e0")])
	await wait_seconds(0.05)
	_replay.skip_to_result()
	for uid in ["p0", "p1"]:
		var view := _replay.get_unit_view(uid)
		assert_false(view.get_motion().is_moving(), uid)
		assert_eq(_body(uid).offset_transform_position, Vector2.ZERO, uid)
		assert_eq(_body(uid).offset_transform_scale, Vector2.ONE, uid)
		assert_eq(view.placeholder.modulate, Color.WHITE, uid)


func test_an_animated_replay_ends_in_the_same_state_as_a_skipped_one() -> void:
	await _start()
	while not _replay._timeline.is_finished():
		_replay.step(0.1)
		await wait_process_frames(1)
	var played := _state()
	await _start()
	_replay.skip_to_result()
	assert_eq(played, _state())


func _state() -> Array:
	var state := []
	for uid in ["p0", "p1", "p2", "p3", "p4", "e0", "e1", "e2", "e3", "e4"]:
		var view := _replay.get_unit_view(uid)
		state.append([uid, view.is_alive(), view.placeholder.get_hp_percent(),
				view.placeholder.get_energy_percent(), view.get_shield_percent(),
				view.get_statuses()])
	return state
