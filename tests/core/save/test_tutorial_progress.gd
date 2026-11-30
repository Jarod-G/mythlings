extends GutTest
## E10-7: the order of the tutorial steps, the first-time hints and what is kept between launches.

const PATH := "user://test_tutorial.cfg"

var _progress: TutorialProgress


func before_each() -> void:
	DirAccess.remove_absolute(PATH)
	_progress = TutorialProgress.new(PATH)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


func test_the_steps_follow_the_screens_to_the_team() -> void:
	for step: String in ["home", "level", "placement", "fight", "result"]:
		assert_eq(_progress.visit(step), step)
	assert_eq(_progress.visit("home"), "team")
	assert_false(_progress.is_done())
	assert_eq(_progress.visit("team"), "")
	assert_true(_progress.is_done())
	assert_eq(_progress.visit("home"), "")


func test_going_back_repeats_the_earlier_line() -> void:
	_progress.visit("placement")
	assert_eq(_progress.visit("home"), "home")
	assert_eq(_progress.visit("level"), "level")
	assert_eq(_progress.visit("placement"), "placement")


func test_after_the_result_only_the_team_step_is_left() -> void:
	_progress.visit("result")
	_progress.visit("home")
	for screen: String in ["level", "placement", "fight", "result"]:
		assert_eq(_progress.visit(screen), "", screen)
	assert_eq(_progress.visit("home"), "team")


func test_the_team_tab_before_a_fight_ends_nothing() -> void:
	_progress.visit("home")
	assert_eq(_progress.visit("team"), "")
	assert_false(_progress.is_done())


func test_a_skipped_guide_never_comes_back() -> void:
	_progress.visit("home")
	_progress.finish()
	assert_eq(TutorialProgress.new(PATH).visit("home"), "")


func test_the_step_reached_is_kept() -> void:
	_progress.visit("result")
	assert_eq(TutorialProgress.new(PATH).visit("home"), "team")


func test_a_player_who_already_won_gets_no_steps() -> void:
	_progress.begin(true)
	assert_eq(_progress.visit("home"), "")


func test_a_guide_already_started_survives_a_win() -> void:
	_progress.visit("result")
	_progress.begin(true)
	assert_false(_progress.is_done())


func test_a_new_player_gets_the_steps() -> void:
	_progress.begin(false)
	assert_eq(_progress.visit("home"), "home")


func test_a_hint_shows_until_it_is_read_even_after_the_guide() -> void:
	_progress.finish()
	for hint: String in TutorialProgress.HINTS:
		assert_eq(_progress.visit(hint), hint)
		assert_eq(_progress.visit(hint), hint)
		_progress.dismiss_hint(hint)
		assert_eq(TutorialProgress.new(PATH).visit(hint), "", hint)
