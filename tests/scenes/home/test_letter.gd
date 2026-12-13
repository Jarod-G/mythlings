extends GutTest
## E10-43: the "Nouveautés" letter, from the side button of Home.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const PATH := "user://test_letter_settings.cfg"
const MONTHS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre",
		"octobre", "novembre", "décembre"]

var _main: Control
var _read: PatchNotesRead
var _notes: PatchNotes


func before_each() -> void:
	DirAccess.remove_absolute(PATH)
	_notes = PatchNotes.load_from(DataLoader.new())


## The messages the letter lists, newest first, as the titles written on its rows.
func _titles() -> Array[String]:
	var titles: Array[String] = []
	for message in _notes.messages("2026-12-31"):
		var parts: PackedStringArray = message["date"].split("-")
		var day := "1er" if int(parts[2]) == 1 else str(int(parts[2]))
		titles.append("Nouveautés du %s %s" % [day, MONTHS[int(parts[1]) - 1]])
	return titles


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


func test_it_lists_one_message_per_update_newest_first_with_a_dot_while_unread() -> void:
	await _open("2026-11-01")
	var letter: LetterPopup = _main.get_letter()
	assert_eq(letter.get_message_titles(), _titles())
	assert_false(letter.is_reading())
	var dates: Array[String] = []
	for message in _notes.messages("2026-12-31"):
		dates.append(message["date"])
	for date in dates:
		assert_eq(letter.has_dot(date), date > "2026-11-01", date)
	assert_true(_main.get_home().has_letter_alert())


func test_opening_a_message_shows_its_devlog_reads_it_and_back_returns_to_the_list() -> void:
	await _open("2026-11-01")
	var letter: LetterPopup = _main.get_letter()
	var biggest: Dictionary = _notes.messages("2026-12-31")[0]
	for message in _notes.messages("2026-12-31"):
		if message["count"] > biggest["count"]:
			biggest = message
	var newest: String = biggest["date"]
	letter.open_message(newest)
	assert_true(letter.is_reading())
	var kinds := letter.get_headings()
	assert_true(kinds[0].begins_with("Nouveau · ") or kinds[0].begins_with("Amélioré · "), kinds[0])
	assert_eq(letter.get_line_texts().size(), biggest["count"])
	assert_eq(letter.get_heading_overline(), "Nouveautés")
	assert_gt(letter.get_line_texts().size(), 1)
	assert_true(_read.read_dates().has(newest), "opening reads it")
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(letter.visible, "back from a devlog is not a close")
	assert_false(letter.is_reading())
	assert_false(letter.has_dot(newest), "its dot is gone")
	assert_true(_main.get_home().has_letter_alert() == (not _unread_dates().is_empty()))


func _unread_dates() -> Array[String]:
	return _notes.unread_dates(_read.last_read(), _read.read_dates(), "2026-12-31")


func test_the_badge_clears_once_every_message_is_read() -> void:
	await _open("2026-11-01")
	var letter: LetterPopup = _main.get_letter()
	for message in _notes.messages("2026-12-31"):
		letter.open_message(message["date"])
	assert_false(_main.get_home().has_letter_alert())


func test_a_new_player_has_only_the_latest_to_read_and_the_history_stays_read() -> void:
	await _open()
	var all := _notes.messages("2026-12-31")
	assert_gt(all.size(), 1)
	_main.get_home().get_letter_button().pressed.emit()
	var letter: LetterPopup = _main.get_letter()
	assert_true(letter.has_dot(all[0]["date"]))
	assert_false(letter.has_dot(all[1]["date"]), "the history behind it is old news")
	letter.open_message(all[0]["date"])
	assert_false(_main.get_home().has_letter_alert(), "reading the latest clears it")
	assert_true(_unread_dates().is_empty())


func test_the_titles_use_the_french_months() -> void:
	await _open("2026-11-01")
	assert_eq(_main.get_letter().long_date("2026-12-03"), "3 décembre")
	assert_eq(_main.get_letter().long_date("2026-02-01"), "1er février")
	assert_eq(_main.get_letter().long_date("2026-02-11"), "11 février")
	assert_eq(_main.get_letter().long_date("nonsense"), "nonsense")


func test_it_opens_by_itself_once_after_an_update() -> void:
	await _open("2026-12-01")
	assert_true(_main.get_letter().visible)
	assert_eq(_main.get_letter().get_message_titles(), _titles())
	_main.get_letter().close()
	_main.show_home()
	assert_false(_main.get_letter().visible, "only once")


func test_the_button_opens_the_history_once_everything_is_read() -> void:
	await _open(_notes.newest_date("", "2026-12-31"))
	assert_false(_main.get_home().has_letter_alert())
	assert_null(_main.get_letter())
	_main.get_home().get_letter_button().pressed.emit()
	assert_true(_main.get_letter().visible)
	assert_eq(_main.get_letter().get_message_titles(), _titles(), "the whole history")


func test_back_closes_the_letter() -> void:
	await _open(_notes.newest_date("", "2026-12-31"))
	_main.get_home().get_letter_button().pressed.emit()
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_main.get_letter().visible)
	assert_true(_main.is_home_shown())


func test_it_fits_the_screen_and_scrolls() -> void:
	await _open(_notes.newest_date("", "2026-12-31"))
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


func test_the_welcome_is_the_oldest_message_on_its_own() -> void:
	await _open("2026-11-01")
	var titles: Array[String] = _main.get_letter().get_message_titles()
	var oldest: Dictionary = _notes.messages("2026-12-31")[-1]
	assert_eq(oldest["notes"][0]["text_key"], "notes.welcome")
	assert_eq(titles[-1], _titles()[-1])
	assert_true(titles[-1].begins_with("Nouveautés du 30 novembre"), titles[-1])



func test_a_devlog_has_a_bold_lead_per_note_and_counted_sections_in_order() -> void:
	await _open("2026-11-01")
	var letter: LetterPopup = _main.get_letter()
	for message in _notes.messages("2026-12-31"):
		letter.open_message(message["date"])
		var expected: Array[String] = []
		for kind: String in PatchNotes.KINDS:
			var count: int = message["notes"].filter(
					func(note: Dictionary) -> bool: return note["kind"] == kind).size()
			if count > 0:
				expected.append("%s · %d" % [tr("ui.letter.kind.%s" % kind), count])
		assert_eq(letter.get_headings(), expected, message["date"])
		assert_eq(letter.get_line_leads().size(), message["count"])
		assert_false("" in letter.get_line_leads(), "a note of %s has no lead" % message["date"])
		letter.go_back()
