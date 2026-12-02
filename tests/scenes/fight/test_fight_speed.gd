extends GutTest
## E10-46: the speed chosen in one fight starts the next ones, and the pause menu keeps it.

const SCENE := "res://scenes/fight/fight_screen.tscn"
const FILE := "user://test_fight_screen_speed.cfg"


func before_each() -> void:
	DirAccess.remove_absolute(FILE)


func after_all() -> void:
	DirAccess.remove_absolute(FILE)


func _screen() -> FightScreen:
	var screen: FightScreen = load(SCENE).instantiate()
	screen.speed_store = FightSpeed.new(FILE)
	screen.result_delay = 0.0
	add_child_autofree(screen)
	return screen


func _fight_input() -> Dictionary:
	var player := []
	var enemy := []
	for i in 5:
		player.append({"monster_id": "ember_fox", "level": 1, "row": i / 3, "col": i % 3})
		enemy.append({"monster_id": "hollow_slime", "source": "enemies", "level": 1,
				"row": i / 3, "col": i % 3})
	return {"version": 1, "mode": "tower", "seed": 42, "teams": {"player": player, "enemy": enemy}}


func _start(screen: FightScreen) -> void:
	screen.start(_fight_input(), FightScreen.load_engine(), FightScreen.load_elements())


func test_the_chosen_speed_starts_the_next_fight_and_the_next_launch() -> void:
	var first := _screen()
	_start(first)
	assert_eq(first.get_replay().speed, 1)
	first.get_replay().cycle_speed()
	first.get_replay().cycle_speed()
	var second := _screen()
	_start(second)
	assert_eq(second.get_replay().speed, 4)


func test_restart_and_pause_keep_the_speed() -> void:
	var screen := _screen()
	_start(screen)
	screen.get_replay().cycle_speed()
	screen.pause()
	screen.resume()
	assert_eq(screen.get_replay().speed, 2)
	screen.play()
	assert_eq(screen.get_replay().speed, 2)
