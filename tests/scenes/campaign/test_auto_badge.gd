extends GutTest
## #1013: the "Auto" badge turns the auto mode on or off during the fight.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]
const LEVEL := "dunes_01"
const HINT_PATH := "user://test_auto_badge.cfg"

var _main: Control
var _kept: Array[bool] = []


func before_each() -> void:
	_kept.clear()
	DirAccess.remove_absolute(HINT_PATH)
	AutoBadge.path = HINT_PATH


func after_each() -> void:
	DirAccess.remove_absolute(HINT_PATH)
	AutoBadge.path = AutoBadge.DEFAULT_PATH


func _open(stars := 3) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	# Owning everything, so that no capture is a new monster (that one stops the mode).
	for id in MonsterCatalog.load_from(DataLoader.new()).ids():
		data["monsters"][id] = {"level": 30, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	for i in TEAM.size():
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	data["campaign"]["stars"] = {LEVEL: stars}
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main._auto.keep_on = func(on: bool) -> void: _kept.append(on)
	_main.get_play_button().pressed.emit()
	await wait_process_frames(2)


func _fight(auto := false) -> AutoBadge:
	var screen: CampaignScreen = _main.get_campaign()
	screen.get_cell(LEVEL).pressed.emit()
	var panel := screen.get_level_panel()
	panel.get_auto_button().button_pressed = auto
	panel.get_fight_button().pressed.emit()
	_main.get_placement().confirm()
	await wait_process_frames(2)
	return _badge()


func _badge() -> AutoBadge:
	return _main.get_fight().get_replay().get_auto_badge()


func _finish() -> ResultScreen:
	_main.get_fight().get_replay().skip_to_result()
	var result: ResultScreen = _main.get_fight().get_result_screen()
	await wait_until(func() -> bool: return result.visible, 5.0)
	return result


func test_on_then_off_in_one_fight_ends_as_a_normal_one() -> void:
	await _open()
	var badge := await _fight()
	assert_true(badge.visible)
	assert_false(badge.is_on())
	badge.get_button().pressed.emit()
	assert_true(badge.is_on())
	badge.get_button().pressed.emit()
	badge.get_button().pressed.emit()
	badge.get_button().pressed.emit()
	assert_false(badge.is_on())
	assert_eq(_kept, [true, false, true, false] as Array[bool])
	var result := await _finish()
	assert_eq(result.get_auto_text(), "")
	assert_false(result.is_auto_counting())


func test_turned_on_during_the_last_hit_counts_this_fight() -> void:
	await _open()
	var badge := await _fight()
	assert_eq(badge.get_text(), tr("ui.auto.hint"), "explained the first time")
	_main.get_fight().get_replay().skip_to_result()
	badge.get_button().pressed.emit()
	var result: ResultScreen = _main.get_fight().get_result_screen()
	await wait_until(func() -> bool: return result.visible, 5.0)
	assert_string_contains(result.get_auto_text(), "Combat 1")
	assert_true(result.is_auto_counting())
	result.auto_continue.emit()
	await wait_process_frames(2)
	assert_true(_badge().is_on())
	assert_eq(_badge().get_text(), tr("ui.auto.count") % [2, 15], "the line shows once")
	assert_string_contains((await _finish()).get_auto_text(), "Combat 2")


func test_off_during_a_run_stops_it_and_the_screen_may_sleep() -> void:
	await _open(1)
	var badge := await _fight(true)
	assert_true(badge.visible, "a running auto, whatever the stars")
	assert_true(badge.is_on())
	assert_true(_kept[-1])
	badge.get_button().pressed.emit()
	assert_false(_kept[-1])
	var result := await _finish()
	assert_eq(result.get_auto_text(), "")


func test_no_badge_under_three_stars() -> void:
	await _open(2)
	assert_false((await _fight()).visible)


func test_no_badge_in_the_other_modes() -> void:
	await _open()
	_main._target = ""
	_main._show_fight(_main.get_campaign().get_campaign().combat_input(LEVEL, _main.player, 1))
	await wait_process_frames(2)
	assert_false(_badge().visible)


func test_the_badge_keeps_the_fight_inside_640_px() -> void:
	await _open()
	await _fight()
	var layout: Control = _main.get_fight().get_replay().get_node("Margin")
	assert_lt(layout.get_combined_minimum_size().y, 640.1)
