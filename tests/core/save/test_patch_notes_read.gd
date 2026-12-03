extends GutTest
## E10-42: the last read date, kept beside the other settings.

const FILE := "user://test_notes_read.cfg"


func before_each() -> void:
	DirAccess.remove_absolute(FILE)


func after_all() -> void:
	DirAccess.remove_absolute(FILE)


func test_an_old_save_has_read_nothing() -> void:
	assert_eq(PatchNotesRead.new(FILE).last_read(), "")


func test_the_date_is_kept_and_other_settings_survive() -> void:
	var other := ConfigFile.new()
	other.set_value("audio", "music", false)
	other.save(FILE)
	PatchNotesRead.new(FILE).mark_read("2026-12-01")
	assert_eq(PatchNotesRead.new(FILE).last_read(), "2026-12-01")
	other.load(FILE)
	assert_false(other.get_value("audio", "music"))


func test_the_build_date_comes_from_build_info() -> void:
	var path := "user://test_build_info.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"code": 3, "date": "2026-12-02"}')
	file.close()
	assert_eq(PatchNotesRead.build_date(path), "2026-12-02")
	DirAccess.remove_absolute(path)
	assert_eq(PatchNotesRead.build_date(path), "")


## E10-66: read one by one, and a file from before keeps what it had.
func test_messages_are_read_one_by_one_and_kept() -> void:
	var read := PatchNotesRead.new(FILE)
	assert_eq(read.read_dates(), PackedStringArray())
	read.mark_message_read("2026-12-03")
	read.mark_message_read("2026-12-03")
	read.mark_message_read("2026-12-01")
	assert_eq(PatchNotesRead.new(FILE).read_dates(), PackedStringArray(["2026-12-03", "2026-12-01"]))
	assert_eq(PatchNotesRead.new(FILE).last_read(), "", "the floor is its own value")


func test_an_old_file_with_only_the_last_read_date_is_migrated_as_it_is() -> void:
	var config := ConfigFile.new()
	config.set_value("notes", "last_read", "2026-12-01")
	config.save(FILE)
	var read := PatchNotesRead.new(FILE)
	assert_eq(read.last_read(), "2026-12-01")
	assert_eq(read.read_dates(), PackedStringArray())
	var notes := PatchNotes.load_from(DataLoader.new())
	for date in notes.unread_dates(read.last_read(), read.read_dates(), "2026-12-31"):
		assert_gt(date, "2026-12-01", "everything up to the old date stays read")


func test_the_offered_letter_is_remembered() -> void:
	var read := PatchNotesRead.new(FILE)
	assert_eq(read.offered(), "")
	read.mark_offered("2026-12-03")
	assert_eq(PatchNotesRead.new(FILE).offered(), "2026-12-03")

