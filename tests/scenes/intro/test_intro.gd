extends GutTest
## E10-56: the intro video, once on a first launch, replayed from the Book.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const FLAG := "user://test_intro_seen.cfg"

var _main: Control
var _seen: IntroSeen


func before_each() -> void:
	DirAccess.remove_absolute(FLAG)
	_seen = IntroSeen.new(FLAG)


func after_all() -> void:
	DirAccess.remove_absolute(FLAG)


func _start(stars := {}) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 12
	data["campaign"]["stars"] = stars
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.intro_seen = _seen
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func test_a_first_launch_plays_the_intro_then_marks_it_seen() -> void:
	await _start()
	assert_true(_main.get_intro().is_playing())
	assert_false(_seen.is_seen())
	_main.get_intro().skip()
	assert_false(_main.get_intro().visible)
	assert_true(_seen.is_seen())


func test_a_launch_after_it_was_seen_goes_straight_to_home() -> void:
	_seen.mark_seen()
	await _start()
	assert_null(_main.get_intro())
	assert_true(_main.is_home_shown())


func test_a_player_with_progress_never_gets_it_on_their_own() -> void:
	await _start({"dunes_01": 1})
	assert_null(_main.get_intro())
	assert_true(_seen.is_seen())


func test_the_skip_button_waits_a_second_then_ends_it() -> void:
	await _start()
	var skip: Button = _main.get_intro().get_skip_button()
	assert_true(skip.disabled)
	await wait_seconds(1.2)
	assert_false(skip.disabled)
	assert_eq(skip.text, "Passer")
	skip.pressed.emit()
	assert_false(_main.get_intro().is_playing())
	assert_true(_seen.is_seen())


func test_android_back_skips_it_once() -> void:
	await _start()
	_main.go_back()
	assert_false(_main.get_intro().is_playing())
	assert_true(_main.get_dialogue().visible, "the opening story")
	_main.go_back()
	assert_false(_main.get_dialogue().visible)
	assert_true(_main.get_placement().visible)


func test_the_music_waits_for_the_video() -> void:
	await _start()
	assert_true(_main._audio.is_music_paused())
	_main.get_intro().skip()
	assert_false(_main._audio.is_music_paused())


func test_the_book_prologue_replays_it_and_returns_to_the_book() -> void:
	_seen.mark_seen()
	await _start()
	_main.show_book()
	var book: BookScreen = _main.get_book()
	assert_eq(book.get_prologue_button().text, "Prologue\nRevoir l'intro")
	book.get_prologue_button().pressed.emit()
	assert_true(_main.get_intro().is_playing())
	_main.get_intro().skip()
	assert_true(book.visible)
	assert_eq(book.get_chapter(), "")


func test_the_video_fills_the_screen_not_stretched() -> void:
	_seen.mark_seen()
	await _start()
	_main.play_intro()
	var player: IntroPlayer = _main.get_intro()
	assert_not_null(player.get_video().stream)
	assert_true(player.color.is_equal_approx(UiPalette.BACKGROUND))
	var shown := player.get_video().get_rect()
	assert_almost_eq(shown.size.x / shown.size.y, 720.0 / 1600.0, 0.001)
	assert_almost_eq(shown.end.y, player.size.y, 0.1, "the subtitles stay at the bottom")


func test_the_video_covers_phones_and_keeps_its_titles() -> void:
	assert_eq(IntroPlayer.video_rect(Vector2(360, 800)), Rect2(0, 0, 360, 800))
	assert_eq(IntroPlayer.video_rect(Vector2(360, 640)), Rect2(0, -160, 360, 800))
	var tablet := IntroPlayer.video_rect(Vector2(480, 640))
	assert_almost_eq(tablet.size.x, 360.0, 0.1, "a wide screen gets bars, not a crop of the titles")


func test_the_tutorial_guide_waits_for_the_end_of_the_intro() -> void:
	await _start()
	assert_eq(_main._guided_screen(), "", "no guide step over the video")
	_main.get_intro().skip()
	assert_eq(_main._guided_screen(), "", "nor over the opening story")
	_main.get_dialogue().skip()
	await wait_process_frames(3)
	assert_eq(_main._guided_screen(), "placement", "the first fight is taught")


## #1036: seen or skipped, the video leads to the prologue, the camp, then the first fight.
func test_the_opening_story_follows_the_intro_and_leads_to_the_first_fight() -> void:
	await _start()
	_main.get_intro().skip()
	var panel: DialoguePanel = _main.get_dialogue()
	assert_true(panel.visible)
	for i in 100:
		if panel.get_next_button().visible:
			break
		panel.next()
	assert_eq(panel.get_line_text(), tr("dialogue.dunes_01_chapter_intro_3.text"))
	assert_eq(panel.get_speaker_text(), "", "the narrator has no plate")
	assert_eq(panel.get_stage().people_count(), 6)
	panel.skip()
	assert_true(_main.get_placement().visible)


func test_a_replayed_intro_opens_nothing() -> void:
	_seen.mark_seen()
	await _start()
	_main.play_intro()
	_main.get_intro().skip()
	assert_false(_main.get_dialogue().visible)
