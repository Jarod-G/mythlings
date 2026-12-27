extends GutTest
## "Monter l'équipe" on the placement (#898).

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control
var _state: PlayerState


func _start(souls := 900000, level := 1) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 30
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": level, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	data["currencies"]["souls"] = souls
	data["currencies"]["gold"] = 900000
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
	_main.show_team_editor()
	await wait_process_frames(2)


func _sheet() -> TeamLevelSheet:
	return _main.get_team_level()


func test_the_button_opens_the_sheet_and_confirm_levels_the_board() -> void:
	await _start()
	var button: Button = _main.get_placement().get_level_button()
	assert_true(button.visible)
	assert_false(button.disabled)
	button.pressed.emit()
	assert_true(_sheet().visible)
	assert_eq(_sheet().get_row_text("ember_fox"), "1 2")
	_sheet().choose(5)
	assert_eq(_sheet().get_plan()["count"], 25)
	_sheet().get_confirm_button().pressed.emit()
	assert_eq(_state.get_monster("ember_fox")["level"], 6)
	for unit: Dictionary in _main.get_placement().board.to_team():
		assert_eq(unit["level"], 6, unit["monster_id"])
	_main.go_back()
	assert_false(_sheet().visible)
	assert_true(_main.get_placement().visible)


func test_short_of_souls_the_button_is_off_and_says_why() -> void:
	await _start(0)
	_main.get_placement().get_level_button().pressed.emit()
	assert_true(_sheet().get_confirm_button().disabled)
	assert_eq(_sheet().get_reason_text(), tr("ui.team_level.short_souls"))


func test_at_the_cap_it_says_so() -> void:
	await _start(900000, 30)
	_main.get_placement().get_level_button().pressed.emit()
	assert_eq(_sheet().get_row_text("ember_fox"), tr("ui.team_level.maxed"))
	assert_eq(_sheet().get_reason_text(), tr("ui.team_level.all_max"))


func test_an_imposed_team_has_no_button() -> void:
	await _start()
	_main.show_challenge_placement(false)
	assert_false(_main.get_placement().get_level_button().visible)
