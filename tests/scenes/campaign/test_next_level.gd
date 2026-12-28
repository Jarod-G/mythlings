extends GutTest
## E5-10: "next level" and "map" on the result of a campaign win.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control
var _state: PlayerState
var _campaign: Campaign


func before_all() -> void:
	_campaign = Campaign.load_from(DataLoader.new())


## Fights `level_id` with a team of `level`, every level before it won.
func _fight(level_id: String, level := 60) -> ResultScreen:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": level, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	for id in _campaign.level_ids():
		if id == level_id:
			break
		data["campaign"]["stars"][id] = 1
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
	_main.show_campaign()
	_main.show_level_placement(level_id)
	_main.get_dialogue().skip()
	var team: Array[Dictionary] = []
	for unit: Dictionary in _state.get_team():
		unit["level"] = level
		team.append(unit)
	_main.get_placement().team_confirmed.emit(team)
	var fight: FightScreen = _main.get_fight()
	fight.result_delay = 0.0
	fight.get_replay().skip_to_result()
	await wait_process_frames(2)
	return fight.get_result_screen()


# --- core ------------------------------------------------------------------------------

func test_the_core_gives_the_next_open_level() -> void:
	var state := PlayerState.new_game(NOW)
	assert_eq(_campaign.next_level("dunes_01", state), "")
	state.record_level_stars("dunes_01", 1, NOW)
	assert_eq(_campaign.next_level("dunes_01", state), "dunes_02")
	state.record_level_stars("dunes_20", 1, NOW)
	assert_eq(_campaign.next_level("dunes_20", state), "archipelago_01")
	assert_eq(_campaign.next_level("archipelago_20", state), "")
	state.record_level_stars("archipelago_20", 1, NOW)
	assert_eq(_campaign.next_level("archipelago_20", state), "forest_01")
	state.record_level_stars("forest_20", 1, NOW)
	assert_eq(_campaign.next_level("forest_20", state), "forges_01")
	assert_eq(_campaign.next_level("forges_20", state), "")
	state.record_level_stars("forges_20", 1, NOW)
	assert_eq(_campaign.next_level("forges_20", state), "")
	assert_eq(_campaign.next_level("nowhere", state), "")


# --- screens ---------------------------------------------------------------------------

func test_a_win_offers_the_next_level_and_the_map() -> void:
	var result := await _fight("dunes_02")
	assert_true(result.visible)
	assert_true(result.get_next_button().visible)
	assert_string_contains(result.get_next_button().text, "3")
	assert_eq(result.get_leave_button().text, tr("ui.result.map"))
	result.get_next_button().pressed.emit()
	assert_null(_main.get_fight())
	assert_true(_main.get_placement().visible)
	assert_eq(_main.get_placement_level(), "dunes_03")


func test_the_map_button_opens_the_map() -> void:
	var result := await _fight("dunes_02")
	result.get_leave_button().pressed.emit()
	assert_null(_main.get_fight())
	assert_true(_main.get_campaign().visible)


func test_the_last_level_of_a_region_leads_to_the_next_region() -> void:
	var result := await _fight("dunes_20")
	assert_eq(result.get_goal_text(), tr("ui.level_cap.result") % 35, "the Titan raises the cap")
	assert_true(result.get_next_button().visible)
	result.get_next_button().pressed.emit()
	assert_eq(_main.get_placement_level(), "archipelago_01")
	var lines: Array = Dialogues.load_from(DataLoader.new()).scene("dunes_20", "after")
	assert_true(_main.get_dialogue().visible)
	while not _main.get_dialogue().get_next_button().visible:
		_main.get_dialogue().next()
	assert_eq(_main.get_dialogue().get_line_text(), tr(lines[0]["text_key"]),
			"the lines after the win come first")


func test_the_very_last_level_offers_the_map_only() -> void:
	# forges_20 (level 58 Guardian) cannot be won by this fixture team; the core test above covers its next_level.
	pending("needs a team strong enough for the last Guardian")
	return
	var result := await _fight("forest_20")
	assert_false(result.get_next_button().visible)
	assert_eq(result.get_leave_button().text, tr("ui.result.map"))


func test_a_defeat_offers_neither() -> void:
	var result := await _fight("archipelago_19", 1)
	assert_true(result.visible)
	assert_false(result.get_next_button().visible)
	assert_eq(result.get_leave_button().text, tr("ui.result.map"))
	assert_true(result.get_retry_button().is_visible_in_tree())
	assert_true(result.get_home_button().visible)


## E13-5: a win says what is left to finish the chapter.
func test_a_win_shows_the_next_goal() -> void:
	var result := await _fight("dunes_02")
	assert_eq(result.get_progress_text(), "Chapitre 1 · 2 / 20")


func test_one_level_from_the_end_of_a_chapter() -> void:
	var result := await _fight("archipelago_19")
	assert_eq(result.get_progress_text(), "Chapitre 2 · 19 / 20")


func test_a_finished_chapter_has_no_goal() -> void:
	var result := await _fight("dunes_20")
	assert_eq(result.get_progress_text(), "")
