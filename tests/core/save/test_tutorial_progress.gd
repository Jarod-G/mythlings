extends GutTest
## E10-7, E12-1: which tutorial line shows on which screen and what is kept between launches.

const PATH := "user://test_tutorial.cfg"
const HINTS: Array[String] = ["grimoire", "well", "echo", "titan"]

var _progress: TutorialProgress


func before_each() -> void:
	DirAccess.remove_absolute(PATH)
	_progress = TutorialProgress.new(PATH)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


## Walks the first session up to its result screen.
func _fight_once() -> void:
	for screen: String in ["home", "level", "placement", "fight", "result"]:
		_progress.visit(screen)


func test_the_steps_follow_the_screens_to_the_team() -> void:
	var screens := ["home", "level", "placement", "fight", "result", "home"]
	var steps := ["first_session", "first_level", "first_placement", "first_fight",
			"first_result", "first_team"]
	for i in screens.size():
		assert_eq(_progress.visit(screens[i]), steps[i])
	assert_false(_progress.is_done())
	assert_eq(_progress.visit("team"), "")
	assert_true(_progress.is_done())
	assert_eq(_progress.visit("home"), "")


func test_a_panel_over_the_last_step_does_not_end_it() -> void:
	_fight_once()
	_progress.visit("home")
	assert_eq(_progress.visit(""), "")
	assert_eq(_progress.visit("home"), "first_team")


func test_before_a_fight_going_back_repeats_the_line() -> void:
	for screen: String in ["home", "level", "placement"]:
		_progress.visit(screen)
	assert_eq(_progress.visit("home"), "first_session")
	assert_eq(_progress.visit("level"), "first_level")
	assert_eq(_progress.visit("placement"), "first_placement")


func test_after_the_result_only_the_team_step_is_left() -> void:
	_fight_once()
	_progress.visit("home")
	for screen: String in ["level", "placement", "fight", "result"]:
		assert_eq(_progress.visit(screen), "", screen)
	assert_eq(_progress.visit("home"), "first_team")


func test_a_step_that_only_talks_is_never_jumped_over() -> void:
	for screen: String in ["home", "level"]:
		_progress.visit(screen)
	assert_eq(_progress.visit("result"), "", "the fight comes first")


func test_next_moves_on_without_ending_the_chain() -> void:
	for screen: String in ["home", "level", "placement", "fight"]:
		_progress.visit(screen)
	_progress.next("first_fight")
	assert_eq(_progress.visit("fight"), "")
	assert_eq(_progress.visit("result"), "first_result")


func test_the_team_tab_before_a_fight_ends_nothing() -> void:
	_progress.visit("home")
	assert_eq(_progress.visit("team"), "")
	assert_false(_progress.is_done())


func test_a_skipped_tutorial_never_comes_back() -> void:
	_progress.visit("home")
	_progress.skip("first_session")
	assert_eq(TutorialProgress.new(PATH).visit("home"), "")


func test_the_step_reached_is_kept() -> void:
	_fight_once()
	assert_eq(TutorialProgress.new(PATH).visit("home"), "first_team")


func test_a_player_who_already_won_gets_no_first_session() -> void:
	_progress.begin(true)
	assert_eq(_progress.visit("home"), "")
	assert_eq(_progress.visit("well"), "well", "the hints remain")


func test_a_session_already_started_survives_a_win() -> void:
	_fight_once()
	_progress.begin(true)
	assert_false(_progress.is_done())


func test_a_hint_shows_until_it_is_read() -> void:
	_progress.skip("first_session")
	for hint in HINTS:
		assert_eq(_progress.visit(hint), hint)
		assert_eq(_progress.visit("home"), "", hint)
		assert_eq(_progress.visit(hint), hint)
		_progress.next(hint)
		assert_eq(TutorialProgress.new(PATH).visit(hint), "", hint)


func test_a_replay_starts_the_tutorial_again() -> void:
	_progress.skip("first_session")
	_progress.skip("well")
	_progress.replay("first_session")
	assert_false(TutorialProgress.new(PATH).is_done())
	assert_eq(_progress.visit("home"), "first_session")
	assert_eq(_progress.visit("well"), "", "the others stay read")
	_progress.replay("well")
	assert_eq(_progress.visit("well"), "well")


func test_a_replay_survives_the_next_launch_of_a_winner() -> void:
	_progress.begin(true)
	_progress.replay("first_session")
	var again := TutorialProgress.new(PATH)
	again.begin(true)
	assert_eq(again.visit("home"), "first_session")


func test_the_file_of_the_first_tutorial_is_read() -> void:
	var config := ConfigFile.new()
	config.set_value("tutorial", "step", 4)
	config.set_value("tutorial", "done", false)
	config.set_value("tutorial", "hints", ["grimoire"])
	config.save(PATH)
	var old := TutorialProgress.new(PATH)
	assert_eq(old.visit("grimoire"), "")
	assert_eq(old.visit("home"), "first_team", "past the result")
	assert_eq(old.visit("well"), "well")
	config.set_value("tutorial", "done", true)
	config.save(PATH)
	assert_true(TutorialProgress.new(PATH).is_done())
