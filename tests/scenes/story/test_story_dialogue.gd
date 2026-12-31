extends GutTest
## E5-9: the story lines before a campaign level and after its first win, skippable.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control
var _state: PlayerState
var _dialogues: Dialogues


func before_all() -> void:
	_dialogues = Dialogues.load_from(DataLoader.new())


## Opens the placement of dunes_01 for a level 30 team that won the levels of `stars`.
func _start(stars := {}) -> PlacementScreen:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 30, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	data["campaign"]["stars"] = stars
	_state = PlayerState.from_dict(data)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.get_play_button().pressed.emit()
	var map: CampaignScreen = _main.get_campaign()
	await wait_process_frames(2)
	map.get_cell("dunes_01").pressed.emit()
	map.get_level_panel().get_fight_button().pressed.emit()
	return _main.get_placement()


func _panel() -> DialoguePanel:
	return _main.get_dialogue()


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func _fight(placement: PlacementScreen) -> void:
	var team: Array[Dictionary] = []
	for unit: Dictionary in _state.get_team():
		unit["level"] = 30
		team.append(unit)
	placement.team_confirmed.emit(team)


## The lines of `moments` of a level as one scene reads them, the first button taken at a choice.
func _scene(level_id: String, moments: Array[String]) -> Array:
	var lines := []
	for moment in moments:
		lines.append_array(_dialogues.steps(level_id, moment).filter(func(step: Dictionary) -> bool:
			return step["kind"] == Dialogues.LINE and step["answer"] in [0, 1]))
	return lines


## Ends the moves until a line or a choice waits for the player.
func _to_line() -> void:
	while _panel().visible and not _panel().get_next_button().visible \
			and _panel().get_choice_buttons().is_empty():
		_panel().next()


func _read(lines: Array) -> void:
	var read := []
	for i in 500:
		_to_line()
		if not _panel().visible:
			break
		if not _panel().get_choice_buttons().is_empty():
			_panel().choose(1)
			continue
		var text := _panel().get_line_text()
		if read.is_empty() or read.back() != text:
			read.append(text)
		if _panel().is_writing():
			_panel().next()
		_panel().next()
	assert_eq(read, lines.map(func(line: Dictionary) -> String: return tr(line["text_key"])))
	assert_false(_panel().visible)


func test_an_unwon_level_opens_with_its_lines() -> void:
	await _start()
	var lines := _scene("dunes_01", Dialogues.BEFORE_LEVEL)
	assert_eq(lines[0]["text_key"], "dialogue.dunes_01_chapter_intro_3.text", "the chapter opens first")
	assert_true(_panel().visible)
	_read(lines)


func test_the_lines_can_be_skipped_by_button_or_back() -> void:
	var placement := await _start()
	_panel().get_skip_button().pressed.emit()
	assert_false(_panel().visible)
	assert_true(placement.visible)
	placement = await _start()
	_back()
	assert_false(_panel().visible)
	assert_true(placement.visible, "back only closes the lines")


func test_a_won_level_stays_quiet() -> void:
	var placement := await _start({"dunes_01": 1})
	assert_false(_panel().visible)
	_fight(placement)
	_back()
	assert_false(_panel().visible)


func test_the_first_win_is_followed_by_its_lines_after_the_fight() -> void:
	var placement := await _start()
	_panel().skip()
	_fight(placement)
	assert_gt(_state.get_level_stars("dunes_01"), 0)
	assert_false(_panel().visible, "not over the replay")
	_main.show_home()
	var lines := _dialogues.scene("dunes_01", "after")
	assert_true(_panel().visible, "the scene after the win")
	_read(_scene("dunes_01", ["after"] as Array[String]))
	assert_false(lines.is_empty())


func test_leaving_a_won_fight_for_home_shows_the_after_lines_of_level_5() -> void:
	var placement := await _start({"dunes_01": 1, "dunes_02": 1, "dunes_03": 1, "dunes_04": 1})
	var map: CampaignScreen = _main.get_campaign()
	_main.show_level_placement("dunes_05")
	_panel().skip()
	_fight(placement)
	assert_gt(_state.get_level_stars("dunes_05"), 0)
	_main.show_home()
	assert_true(_panel().visible)
	_to_line()
	assert_eq(_panel().get_line_text(), tr(_dialogues.scene("dunes_05", "after")[0]["text_key"]))
	assert_not_null(map)


## E12-9: a scene is read once, whatever happens to the level.
func test_a_scene_never_plays_twice_even_on_an_unwon_level() -> void:
	await _start()
	assert_true(_panel().visible)
	_panel().skip()
	_main.show_level_placement("dunes_01")
	assert_false(_panel().visible, "a second try of an unwon level stays quiet")


func test_a_level_with_a_story_to_read_shows_a_scroll() -> void:
	await _start()
	var map: CampaignScreen = _main.get_campaign()
	map.show_state(_state)
	_main.story_seen.mark_seen("dunes_01", "after")
	map.show_state(_state)
	assert_false(map.get_cell("dunes_01").story, "all read")
	var fresh := StorySeen.new()
	map.story_seen = fresh
	map.show_state(_state)
	assert_true(map.get_cell("dunes_01").story, "unread: the scroll")
	fresh.mark_seen("dunes_01", "before")
	map.show_state(_state)
	assert_true(map.get_cell("dunes_01").story, "the chapter intro is still to read")
	fresh.mark_seen("dunes_01", "chapter_intro")
	fresh.mark_seen("dunes_01", "after")
	map.show_state(_state)
	assert_false(map.get_cell("dunes_01").story)
	assert_false(map.get_cell("dunes_02").story, "no lines, no scroll")


func test_story_seen_is_kept_in_the_file() -> void:
	var path := "user://test_story_seen.cfg"
	DirAccess.remove_absolute(path)
	var seen := StorySeen.new(path)
	assert_false(seen.is_seen("dunes_01", "before"))
	seen.mark_seen("dunes_01", "before")
	assert_true(StorySeen.new(path).is_seen("dunes_01", "before"))
	assert_false(StorySeen.new(path).is_seen("dunes_01", "after"))
	DirAccess.remove_absolute(path)


func test_a_won_level_never_wears_a_scroll_even_with_nothing_read() -> void:
	await _start({"dunes_01": 3})
	var map: CampaignScreen = _main.get_campaign()
	map.story_seen = StorySeen.new()
	map.show_state(_state)
	assert_false(map.get_cell("dunes_01").story, "its scenes can no longer play")


## E12-9 part 2: a guardian level opens with its Titan and its first win closes the chapter.
func test_the_titan_level_frames_the_chapter() -> void:
	var stars := {}
	for i in range(1, 20):
		stars["dunes_%02d" % i] = 3
	var placement := await _start(stars)
	_panel().skip()
	_main.show_level_placement("dunes_20")
	var before := _scene("dunes_20", Dialogues.BEFORE_LEVEL)
	assert_eq(before[0]["speaker_key"], "monster.cinder_titan.name")
	_read(before)
	_fight(placement)
	if _state.get_level_stars("dunes_20") == 0:
		pending("team too weak for dunes_20")
		return
	_main.show_home()
	var after := _scene("dunes_20", Dialogues.AFTER_WIN)
	assert_eq(after[after.size() - 1]["speaker_key"], "speaker.storyteller.name")
	_read(after)
	_main.show_level_placement("dunes_20")
	assert_false(_panel().visible, "each moment once")


## #878: the auto mode never skips a scene, it waits until the player is back.
func test_the_lines_of_a_first_win_wait_for_the_auto_mode_to_end() -> void:
	var placement := await _start({"dunes_01": 1, "dunes_02": 1, "dunes_03": 1, "dunes_04": 1})
	_main.show_level_placement("dunes_05")
	_panel().skip()
	_fight(placement)
	_main._auto.keep_on = func(_on: bool) -> void: pass
	_main._auto.begin("dunes_05", _state.get_team())
	_main._auto_next_run()
	assert_false(_panel().visible, "not over the fight of the auto mode")
	_main.show_home()
	assert_true(_panel().visible)
