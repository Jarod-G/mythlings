extends GutTest
## #937: the sheet of a rank plate.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["monsters"]["ember_fox"] = {"level": 1, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	data["expeditions"]["last_collected_at"] = NOW
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func test_the_locked_quests_open_the_sheet_which_leads_to_the_map() -> void:
	_main.get_home().get_quests_button().pressed.emit()
	var sheet: RankSheet = _main.get_rank_sheet()
	assert_true(sheet.visible)
	assert_eq(sheet.get_lines()[0], tr("ui.home.rank") % 1)
	assert_gte(sheet.get_go_button().custom_minimum_size.y, 44.0)
	sheet.get_go_button().pressed.emit()
	assert_false(sheet.visible)
	assert_false(_main.get_home().visible)


func test_back_closes_the_sheet() -> void:
	_main.open_rank_sheet(3)
	_main.go_back()
	assert_false(_main.get_rank_sheet().visible)
	assert_true(_main.get_home().visible)
