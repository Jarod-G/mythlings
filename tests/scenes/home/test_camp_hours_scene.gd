extends GutTest
## #869: Home follows the hour of the phone, with a short cross-fade.

var _hour := 12


func before_each() -> void:
	_hour = 12
	CampArt.clock = func() -> int: return _hour


func after_each() -> void:
	CampArt.clock = CampArt.system_hour


func _backdrop() -> HomeBackdrop:
	var backdrop := HomeBackdrop.new()
	backdrop.size = Vector2(360, 554)
	add_child_autofree(backdrop)
	return backdrop


func test_the_hour_at_opening() -> void:
	var backdrop := _backdrop()
	assert_eq(backdrop.get_hour(), "day")
	assert_false(backdrop.is_changing_hour())


func test_an_hour_changing_with_the_game_open_fades() -> void:
	var backdrop := _backdrop()
	_hour = 18
	backdrop.refresh_hour()
	assert_eq(backdrop.get_hour(), "evening")
	assert_true(backdrop.is_changing_hour())
	backdrop.step(HomeBackdrop.HOUR_FADE_SECONDS + 0.01)
	assert_false(backdrop.is_changing_hour(), "the old pictures are let go")


func test_reduce_motion_changes_at_once() -> void:
	var backdrop := _backdrop()
	backdrop.set_reduce_motion(true)
	_hour = 7
	backdrop.refresh_hour()
	assert_eq(backdrop.get_hour(), "morning")
	assert_false(backdrop.is_changing_hour())


func test_coming_back_to_home_looks_at_the_clock() -> void:
	var backdrop := _backdrop()
	backdrop.hide()
	_hour = 22
	backdrop.show()
	assert_eq(backdrop.get_hour(), "night")


func test_the_profile_picture_follows_and_lets_go_when_hidden() -> void:
	var picture := CampPicture.new()
	picture.size = CampPicture.CUT.size
	add_child_autofree(picture)
	await wait_process_frames(2)
	picture.hide()
	_hour = 22
	picture.show()
	await wait_process_frames(2)
	assert_eq(picture.get_hour(), "night")
