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
