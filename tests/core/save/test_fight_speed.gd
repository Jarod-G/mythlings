extends GutTest
## E10-46: the chosen fight speed is kept, with a fallback to an allowed one.

const FILE := "user://test_fight_speed.cfg"
const ALL: Array[int] = [1, 2, 4]


func before_each() -> void:
	DirAccess.remove_absolute(FILE)


func after_all() -> void:
	DirAccess.remove_absolute(FILE)


func test_nothing_saved_is_the_first_speed() -> void:
	assert_eq(FightSpeed.new(FILE).load_speed(ALL), 1)


func test_the_speed_survives_a_restart() -> void:
	FightSpeed.new(FILE).save_speed(4)
	assert_eq(FightSpeed.new(FILE).load_speed(ALL), 4)


func test_a_locked_speed_falls_back_to_the_highest_allowed() -> void:
	FightSpeed.new(FILE).save_speed(4)
	assert_eq(FightSpeed.new(FILE).load_speed([1, 2]), 2)
	assert_eq(FightSpeed.new(FILE).load_speed([1]), 1)


func test_other_settings_are_kept() -> void:
	var other := ConfigFile.new()
	other.set_value("audio", "music", false)
	other.save(FILE)
	FightSpeed.new(FILE).save_speed(2)
	other.load(FILE)
	assert_false(other.get_value("audio", "music"))


func test_x3_loads_and_a_stored_x4_becomes_x3() -> void:
	FightSpeed.new(FILE).save_speed(3)
	assert_eq(FightSpeed.new(FILE).load_speed(CombatReplay.SPEEDS), 3)
	FightSpeed.new(FILE).save_speed(4)
	assert_eq(FightSpeed.new(FILE).load_speed(CombatReplay.SPEEDS), 3)
