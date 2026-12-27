extends GutTest
## #800: the moment of a duo: thread, step forward, name, "Nouveau duo !" once, then the hit.

const SCENE := "res://scenes/combat/combat_replay.tscn"
const LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"

var _replay: CombatReplay
var _moment: DuoMoment


func before_each() -> void:
	_replay = load(SCENE).instantiate()
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	frame.theme = load("res://ui/themes/main_theme.tres")
	add_child_autofree(frame)
	frame.add_child(_replay)
	_replay.setup(JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH)))
	_moment = _replay.get_duo_moment()
	await wait_process_frames(2)


func _duo(side := "player") -> Dictionary:
	var prefix := "p" if side == "player" else "e"
	return {"t": 0.1, "type": "duo", "actor": {"uid": prefix + "0", "side": side},
			"partner": {"uid": prefix + "1", "side": side}, "targets": [], "link_id": "solar_court"}


func test_the_name_shows_and_both_step_forward() -> void:
	_replay._show_events([_duo()], true)
	assert_eq(_moment.get_label_texts(), ["La cour du soleil"])
	assert_eq(_moment.time_scale(), UltimateMoment.SLOW)
	_moment.step(0.3)
	for uid: String in ["p0", "p1"]:
		assert_lt(_replay.get_unit_view(uid).offset_transform_position.y, 0.0, uid)
	_moment.step(DuoMoment.LENGTH)
	assert_false(_moment.is_playing())
	assert_eq(_replay.get_unit_view("p0").offset_transform_position, Vector2.ZERO)
	assert_eq(DuoMoment.LENGTH, UltimateMoment.LENGTH)


func test_new_duo_is_told_once_and_only_to_the_player() -> void:
	_replay.new_duos = ["solar_court"]
	_replay._show_events([_duo("enemy")], true)
	assert_eq(_moment.get_label_texts(), ["La cour du soleil"])
	_moment.clear()
	_replay._show_events([_duo()], true)
	assert_eq(_moment.get_label_texts(), ["Nouveau duo !", "La cour du soleil"])
	_moment.clear()
	_replay._show_events([_duo()], true)
	assert_eq(_moment.get_label_texts(), ["La cour du soleil"])


func test_shorter_at_higher_speed_without_slowdown_at_x3() -> void:
	_replay.speed = 3
	_replay._show_events([_duo()], true)
	assert_eq(_moment.time_scale(), 1.0)
	assert_almost_eq(_moment.time_left(), DuoMoment.LENGTH / 3.0, 0.001)


func test_it_waits_for_the_hit_of_the_ultimate_that_calls_it() -> void:
	var ultimate := {"t": 0.1, "type": "ultimate", "actor": {"uid": "p1", "side": "player"},
			"targets": [{"uid": "e0"}], "skill_id": "ember_fox_ultimate"}
	_replay._show_events([ultimate, _duo()], true)
	assert_eq(_moment.get_label_texts(), [], "the ultimate first")
	assert_almost_eq(_moment.time_left(), UltimateMoment.LABEL_SECONDS + DuoMoment.LENGTH, 0.001)
	_moment.step(UltimateMoment.LABEL_SECONDS)
	assert_eq(_moment.get_label_texts(), ["La cour du soleil"])


func test_skipping_ends_it() -> void:
	_replay._show_events([_duo()], true)
	_replay.skip_to_result()
	assert_false(_moment.is_playing())
