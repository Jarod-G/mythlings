extends GutTest
## #915: the plate of the goal on Home.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["monsters"]["ember_fox"] = {"level": 1, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	data["expeditions"]["last_collected_at"] = NOW
	data["storyteller"]["rank"] = 3
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func test_the_house_shows_and_leads_to_the_profile() -> void:
	var plate: GoalPlate = _main.get_home().get_goal_plate()
	assert_true(plate.visible)
	assert_eq(plate.get_line_text(), tr("ui.goal.ranks") % 2)
	assert_between(plate.size.y, GoalPlate.HEIGHT, GoalPlate.HEIGHT + 2.0)
	plate.pressed.emit()
	assert_true(_main.get_profile_screen().visible)


func test_no_goal_no_plate() -> void:
	_main.get_home().show_goal({})
	assert_false(_main.get_home().get_goal_plate().visible)
