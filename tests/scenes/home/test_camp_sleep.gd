extends GutTest
## #955: at night the team sleeps around the fire, one watching.

const TEAM: Array[String] = ["pyrofox", "mossling", "zapkit"]

var _hour := 23
var _night := 0


func before_each() -> void:
	_hour = 23
	_night = 0
	CampArt.clock = func() -> int: return _hour
	HomeSleep.night_clock = func() -> int: return _night


func after_each() -> void:
	CampArt.clock = CampArt.system_hour
	HomeSleep.night_clock = HomeSleep.system_night


func _camp(team := TEAM) -> Array:
	var backdrop := HomeBackdrop.new()
	backdrop.size = Vector2(360, 554)
	add_child_autofree(backdrop)
	backdrop.set_team(PackedStringArray(team))
	var sleep := HomeSleep.new(backdrop)
	add_child_autofree(sleep)
	sleep.advance(0.0)
	return [backdrop, sleep]


func _asleep(sleep: HomeSleep, count: int) -> Array:
	return range(count).filter(sleep.is_asleep)


func test_asleep_at_night_but_the_watcher() -> void:
	var camp := _camp()
	assert_eq(camp[1].watcher(), 0)
	assert_eq(_asleep(camp[1], 3), [1, 2])
	assert_eq(camp[0].get_bodies()[1].modulate, HomeSleep.TINT)
	assert_eq(camp[0].get_bodies()[0].modulate, Color.WHITE)


func test_awake_by_day() -> void:
	_hour = 12
	var camp := _camp()
	assert_eq(camp[1].watcher(), -1)
	assert_eq(_asleep(camp[1], 3), [])


func test_another_watcher_the_next_night() -> void:
	var camp := _camp()
	_night = 1
	camp[1].advance(0.0)
	assert_eq(_asleep(camp[1], 3), [0, 2])


func test_a_monster_alone_sleeps() -> void:
	var camp := _camp(["pyrofox"] as Array[String])
	assert_true(camp[1].is_asleep(0))


func test_woken_then_asleep_again() -> void:
	var camp := _camp()
	camp[1].wake(1)
	assert_false(camp[1].is_asleep(1))
	camp[1].advance(HomeSleep.WAKE_SECONDS + 0.1)
	assert_true(camp[1].is_asleep(1))


func test_a_sleeper_does_not_hop() -> void:
	var camp := _camp()
	for i in 100:
		camp[0].step(0.1)
		assert_false(camp[0].is_hopping(1))


func test_a_tap_at_home_wakes() -> void:
	var home: HomeScreen = load("res://scenes/home/home_screen.tscn").instantiate()
	add_child_autofree(home)
	home.show_team(PackedStringArray(TEAM))
	var sleep := home.get_sleep()
	sleep.advance(0.0)
	assert_true(sleep.is_asleep(1))
	home.get_petting().pet(1)
	assert_false(sleep.is_asleep(1))
