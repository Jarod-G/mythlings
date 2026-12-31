extends GutTest
## #750, #855: the moment of an ultimate: label, slowdown, one full cast per 3 s, the player first.

const SCENE := "res://scenes/combat/combat_replay.tscn"
const LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"

var _replay: CombatReplay
var _moment: UltimateMoment


func before_each() -> void:
	_replay = load(SCENE).instantiate()
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_replay)
	_replay.setup(JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH)))
	_moment = _replay.get_ultimate_moment()
	await wait_process_frames(2)


func _ultimate(actor: String, t := 0.1) -> Dictionary:
	var side := "player" if actor.begins_with("p") else "enemy"
	var other := "e0" if side == "player" else "p0"
	return {"t": t, "type": "ultimate", "actor": {"uid": actor, "side": side}, "targets":
			[{"uid": other}], "skill_id": "ember_fox_ultimate"}


func test_the_fight_slows_during_a_full_cast_then_goes_on() -> void:
	_replay._show_events([_ultimate("p0")], true)
	assert_eq(_moment.time_scale(), UltimateMoment.SLOW)
	assert_eq(_moment.get_label_texts(), ["Vague de braises"])
	_moment.step(UltimateMoment.LABEL_SECONDS)
	assert_eq(_moment.get_label_texts(), [], "leaves once the hit has shown")
	_moment.step(UltimateMoment.LENGTH - UltimateMoment.LABEL_SECONDS)
	assert_eq(_moment.time_scale(), 1.0)
	assert_lt(UltimateMoment.LENGTH, 1.0)


func test_one_full_cast_per_three_seconds_the_players_first() -> void:
	_replay._show_events([_ultimate("e0"), _ultimate("p0")], true)
	var casts := _moment.get_casts()
	assert_eq(casts.size(), 2, "both keep their aura and effect")
	assert_eq(casts.map(func(c: Dictionary) -> Array: return [c["side"], c["full"]]),
			[["player", true], ["enemy", false]])
	assert_false(_moment.claim_full(2.9))
	assert_true(_moment.claim_full(3.1))


func test_the_label_sits_above_its_caster_inside_the_screen() -> void:
	_replay._show_events([_ultimate("p0")], true)
	var box: Control = _moment.get_labels()[0]
	var picture := _replay.get_unit_view("p0").get_picture().get_global_rect()
	assert_lte(box.get_global_rect().end.y, picture.position.y)
	assert_true(_replay.get_global_rect().grow(0.5).encloses(box.get_global_rect()))


func test_two_casts_at_once_do_not_overlap() -> void:
	_replay._show_events([_ultimate("p0"), _ultimate("p0")], true)
	var boxes := _moment.get_labels()
	assert_eq(boxes.size(), 2)
	assert_false(boxes[0].get_rect().intersects(boxes[1].get_rect()))


func test_every_element_has_its_strips_before_the_fight() -> void:
	for element: String in FightEffects.STYLES:
		assert_eq(_moment.strip(element, "charge").get_size(),
				Vector2(6 * UltimateMoment.CHARGE_FRAME, UltimateMoment.CHARGE_FRAME), element)
		assert_eq(_moment.strip(element, "cast").get_size(),
				Vector2(6 * UltimateMoment.CAST_FRAME, UltimateMoment.CAST_FRAME), element)
		assert_eq(_moment.strip(element, "impact").get_size(),
				Vector2(6 * UltimateMoment.IMPACT_FRAME, UltimateMoment.IMPACT_FRAME), element)
	assert_almost_eq(UltimateMoment.LANDS + UltimateMoment.IMPACT_SECONDS, UltimateMoment.LENGTH, 0.001)


func test_x3_and_the_auto_mode_keep_the_effect_without_slowdown() -> void:
	for quiet: bool in [false, true]:
		_moment.clear()
		_replay.quiet_moments = quiet
		_replay.speed = 1 if quiet else 3
		_replay._show_events([_ultimate("p0")], true)
		assert_false(_moment.get_casts()[0]["full"])
		assert_eq(_moment.time_scale(), 1.0)
		assert_eq(_moment.get_label_texts(), ["Vague de braises"])


func test_nothing_is_thrown_at_a_friend() -> void:
	var cast := _ultimate("p0")
	cast["targets"] = [{"uid": "p0"}, {"uid": "e0"}]
	_replay._show_events([cast], true)
	assert_eq(_moment.get_casts()[0]["targets"].map(func(target: Dictionary) -> bool:
		return target["friend"]), [true, false])


func test_a_hidden_fight_has_no_moment() -> void:
	_replay.hide()
	_replay._show_events([_ultimate("p0")], true)
	assert_false(_moment.is_playing())


func test_skip_and_pause() -> void:
	_replay._show_events([_ultimate("p0")], true)
	_replay.set_paused(true)
	await wait_seconds(0.2)
	assert_eq(_moment.get_casts()[0]["age"], 0.0, "frozen")
	_replay.set_paused(false)
	_replay.skip_to_result()
	assert_false(_moment.is_playing())
