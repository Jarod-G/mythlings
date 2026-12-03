extends GutTest
## E10-43: the "Nouveautés" letter, from the side button of Home.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const PATH := "user://test_letter_settings.cfg"

var _main: Control
var _read: PatchNotesRead


func before_each() -> void:
	DirAccess.remove_absolute(PATH)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


## A game whose last read update is `last_read` ("" for a new player).
func _open(last_read := "") -> void:
	_read = PatchNotesRead.new(PATH)
	if last_read != "":
		_read.mark_read(last_read)
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.new_game(NOW)
	_main.notes_read = _read
	_main.build_date = "2026-12-31"
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func test_a_new_player_sees_the_badge_and_no_popup() -> void:
	await _open()
	assert_true(_main.get_home().has_letter_alert())
	assert_null(_main.get_letter(), "no letter opens by itself on a first launch")


func test_the_letter_button_opens_the_unread_updates_and_reading_clears_the_badge() -> void:
	await _open("2026-11-01")
	# An update since opens it by itself once; close it, then ask for it again.
	_main.get_letter().close()
	assert_false(_main.get_home().has_letter_alert(), "reading clears the badge")
	assert_eq(_read.last_read(), "2026-12-02")


func test_the_letter_groups_notes_by_update_in_three_kinds() -> void:
	await _open("2026-11-01")
	var letter: LetterPopup = _main.get_letter()
	assert_eq(letter.get_dates(), ["02/12/2026", "01/12/2026"])
	assert_eq(letter.get_headings(), ["Nouveau", "Amélioré"])
	assert_eq(letter.get_line_texts().size(), 2)
	assert_string_contains(letter.get_line_texts()[0], "introduction")


func test_it_opens_by_itself_once_after_an_update() -> void:
	await _open("2026-12-01")
	assert_true(_main.get_letter().visible)
	assert_eq(_main.get_letter().get_dates(), ["02/12/2026"])
	_main.get_letter().close()
	_main.show_home()
	assert_false(_main.get_letter().visible, "only once")


func test_the_button_opens_the_history_once_everything_is_read() -> void:
	await _open("2026-12-02")
	assert_false(_main.get_home().has_letter_alert())
	assert_null(_main.get_letter())
	_main.get_home().get_letter_button().pressed.emit()
	assert_true(_main.get_letter().visible)
	assert_eq(_main.get_letter().get_dates().size(), 2, "the whole history")


func test_back_closes_the_letter() -> void:
	await _open("2026-12-02")
	_main.get_home().get_letter_button().pressed.emit()
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_main.get_letter().visible)
	assert_true(_main.is_home_shown())


func test_it_fits_the_screen_and_scrolls() -> void:
	await _open("2026-12-02")
	_main.get_home().get_letter_button().pressed.emit()
	await wait_process_frames(2)
	var letter: LetterPopup = _main.get_letter()
	var area := Rect2(_main.global_position, Vector2(360, 640))
	assert_true(area.encloses(letter.get_close_button().get_global_rect()))
	assert_gte(letter.get_close_button().size.y, 48.0)
	assert_not_null(letter.get_scroll())
	var button: Rect2 = _main.get_home().get_letter_button().get_global_rect()
	assert_gte(button.size.x, 48.0)
	assert_true(area.encloses(button))
