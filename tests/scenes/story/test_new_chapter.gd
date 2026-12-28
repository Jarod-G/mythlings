extends GutTest
## #879: the card of the rewritten chapter 1, the end at the camp and the loading time.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control


func _open(stars: Dictionary) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["monsters"]["ember_fox"] = {"level": 5, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	data["expeditions"]["last_collected_at"] = NOW
	data["campaign"]["stars"] = stars
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.offer_story_replay = true
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func test_a_player_past_the_levels_is_offered_the_scenes_once() -> void:
	await _open({"dunes_01": 1, "dunes_03": 1})
	assert_true(_main.get_story_card().visible)
	_main.answer_story_card(true)
	assert_false(_main.get_story_card().visible)
	assert_true(_main.get_dialogue().visible)
	assert_true(_main.story_seen.is_seen("dunes_03", "after"))
	_main.get_dialogue().skip()
	_main.show_home()
	assert_false(_main.get_story_card().visible)


func test_later_keeps_the_scenes_for_the_book() -> void:
	await _open({"dunes_01": 1})
	_main.go_back()
	assert_false(_main.get_story_card().visible)
	assert_false(_main.get_dialogue().visible)
	assert_true(_main.story_seen.is_seen("dunes_01", "before"))


func test_a_new_player_has_no_card() -> void:
	await _open({})
	assert_null(_main.get_story_card())


func test_every_scene_loads_under_200_ms() -> void:
	await _open({})
	var dialogues := Dialogues.load_from(DataLoader.new())
	var worst := 0.0
	for level_id in ["dunes_01", "dunes_03", "dunes_05", "dunes_08", "dunes_10", "dunes_15",
			"dunes_18", "dunes_20"]:
		for moment: String in ["before", "after"]:
			var steps := dialogues.steps(level_id, moment)
			if steps.is_empty():
				continue
			var from := Time.get_ticks_usec()
			_main._show_scene(steps)
			worst = maxf(worst, (Time.get_ticks_usec() - from) / 1000.0)
			_main.get_dialogue().skip()
	gut.p("worst scene load: %.1f ms" % worst)
	assert_lt(worst, 200.0)
