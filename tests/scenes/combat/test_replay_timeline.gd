extends GutTest
## E2-1: the replay timeline copies the C1 "after" values, beat by beat, without the engine.

const LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"


func _example_log() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH))


func test_spawns_are_shown_at_start() -> void:
	var timeline := ReplayTimeline.new(_example_log())
	timeline.advance(0.0)
	assert_eq(timeline.units.size(), 10)
	var fox: Dictionary = timeline.units["p0"]
	assert_eq(fox["side"], "player")
	assert_eq([fox["row"], fox["col"]], [0, 0])
	assert_eq(fox["monster_id"], "ember_fox")
	assert_eq([fox["hp"], fox["max_hp"]], [300, 300])
	assert_true(fox["alive"])


func test_start_of_fight_effects_apply_at_zero() -> void:
	var timeline := ReplayTimeline.new(_example_log())
	timeline.advance(0.0)
	assert_eq(timeline.units["p1"]["shield"], 60)
	assert_eq(timeline.units["p2"]["energy"], 30)


func test_events_wait_for_their_time() -> void:
	var timeline := ReplayTimeline.new(_example_log())
	timeline.advance(0.7)
	assert_true(timeline.units["e3"]["alive"])
	var applied := timeline.advance(0.1)
	assert_false(timeline.units["e3"]["alive"], "e3 dies at t = 0.8")
	assert_eq(timeline.units["e3"]["hp"], 0)
	assert_eq(timeline.units["p4"]["energy"], 55)
	assert_eq(applied.size(), 4, "action, damage, energy, death of the 0.8 beat")


func test_damage_through_shield_copies_hp_and_shield() -> void:
	var timeline := ReplayTimeline.new(_example_log())
	timeline.advance(1.2)
	assert_eq(timeline.units["p1"]["hp"], 400)
	assert_eq(timeline.units["p1"]["shield"], 40)


func test_heal_copies_hp() -> void:
	var timeline := ReplayTimeline.new(_example_log())
	timeline.advance(2.0)
	assert_eq(timeline.units["p0"]["hp"], 280)


func test_status_apply_and_remove() -> void:
	var timeline := ReplayTimeline.new(_example_log())
	timeline.advance(2.6)
	assert_eq(timeline.units["e4"]["statuses"], ["stun"])
	timeline.advance(0.3)
	assert_eq(timeline.units["e4"]["statuses"], [])


func test_skip_to_end_gives_the_final_state() -> void:
	var timeline := ReplayTimeline.new(_example_log())
	timeline.skip_to_end()
	assert_true(timeline.is_finished())
	assert_eq(timeline.end_event()["winner"], "player")
	for uid in ["e0", "e1", "e2", "e3", "e4"]:
		assert_false(timeline.units[uid]["alive"], uid)
	assert_eq(timeline.units["p4"]["energy"], 0)
	assert_eq(timeline.duration(), 3.0)


func test_not_finished_before_end_event() -> void:
	var timeline := ReplayTimeline.new(_example_log())
	timeline.advance(2.99)
	assert_false(timeline.is_finished())
	timeline.advance(0.01)
	assert_true(timeline.is_finished())


func test_bad_log_is_finished_and_empty() -> void:
	var timeline := ReplayTimeline.new({"version": 1})
	assert_true(timeline.is_finished())
	assert_eq(timeline.units.size(), 0)
	assert_eq(timeline.end_event(), {})
