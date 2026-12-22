extends GutTest
## E10-42: unread patch notes, grouped by update date.

const DIR := "res://tests/fixtures/patch_notes"
var _loader := DataLoader.new()
var _notes: PatchNotes


func before_each() -> void:
	_loader = DataLoader.new()
	_notes = PatchNotes.load_from(_loader, DIR)


func _dates(groups: Array[Dictionary]) -> Array:
	return groups.map(func(g: Dictionary) -> String: return g["date"])


func test_nothing_read_shows_only_the_latest_update_of_the_build() -> void:
	var groups := _notes.unread("", "2026-12-03")
	assert_eq(_dates(groups), ["2026-12-01"])
	assert_eq(groups[0]["notes"].size(), 2)


func test_notes_are_grouped_by_date_newest_first_with_new_before_improved() -> void:
	var groups := _notes.unread("2026-11-01", "2026-12-31")
	assert_eq(_dates(groups), ["2026-12-05", "2026-12-01", "2026-11-20"])
	assert_eq(groups[1]["notes"][0], {"kind": "new", "text_key": "notes.c"})
	assert_eq(groups[1]["notes"][1]["kind"], "improved")


func test_notes_newer_than_the_build_stay_hidden() -> void:
	assert_eq(_dates(_notes.unread("2026-11-01", "2026-12-01")), ["2026-12-01", "2026-11-20"])


func test_after_a_read_nothing_is_left() -> void:
	var read := _notes.newest_date("", "2026-12-03")
	assert_eq(read, "2026-12-01")
	assert_true(_notes.unread(read, "2026-12-03").is_empty())
	assert_eq(_notes.newest_date(read, "2026-12-03"), read)


func test_an_unknown_build_date_has_no_upper_limit() -> void:
	assert_eq(_dates(_notes.unread("2026-12-01", "")), ["2026-12-05"])


func test_the_files_come_sorted_by_date_then_id() -> void:
	var table := _loader.load_table("patch_notes", DIR)
	assert_eq(table.keys(), ["a", "b", "c", "d"])
	assert_eq(_loader.errors, PackedStringArray())


func test_an_id_in_two_files_is_refused() -> void:
	var folder := "user://test_notes/patch_notes"
	DirAccess.make_dir_recursive_absolute(folder)
	for date: String in ["2026-12-01", "2026-12-02"]:
		var file := FileAccess.open(folder.path_join(date + "_a.csv"), FileAccess.WRITE)
		file.store_string("id,date,kind,text_key\na,%s,new,notes.a\n" % date)
		file.close()
	var table := _loader.load_table("patch_notes", "user://test_notes")
	assert_eq(_loader.errors.size(), 1)
	assert_eq(table["a"]["date"], "2026-12-01")
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	assert_true(_loader.load_table("patch_notes", "user://test_notes").is_empty(), "empty folder")
	DirAccess.remove_absolute(folder)
	assert_true(_loader.load_table("patch_notes", "user://test_notes").is_empty(), "no folder")
	DirAccess.remove_absolute("user://test_notes")


## A note file without its "keep" import would be taken for a translation.
func test_each_shipped_file_is_one_note_named_after_it_and_kept_as_is() -> void:
	var folder := DataLoader.DATA_DIR.path_join("patch_notes")
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() != "csv":
			continue
		var path := folder.path_join(file)
		var rows := _loader.parse_file(path, DataLoader.SCHEMAS["patch_notes"])
		assert_eq(rows.size(), 1, file)
		for row: Dictionary in rows.values():
			assert_eq(file, "%s_%s.csv" % [row["date"], row["id"]])
		assert_string_contains(FileAccess.get_file_as_string(path + ".import"), "importer=\"keep\"")


func test_bad_rows_are_reported() -> void:
	var loader := DataLoader.new()
	var table := {"x": {"id": "x", "date": "soon", "kind": "new", "text_key": "k"},
			"y": {"id": "y", "date": "2026-12-01", "kind": "tech", "text_key": "k"}}
	var notes := PatchNotes.new(loader, table)
	assert_eq(loader.errors.size(), 2)
	assert_true(notes.unread("", "").is_empty())


func test_the_real_data_loads_and_every_key_has_a_french_text() -> void:
	var loader := DataLoader.new()
	var real := PatchNotes.load_from(loader)
	assert_eq(loader.errors.size(), 0)
	for group in real.unread("2000-01-01", ""):
		for note in group["notes"]:
			assert_ne(tr(note["text_key"]), note["text_key"])


## E10-44: the shipped notes open on a welcome line and every line is French text.
func test_the_shipped_notes_welcome_the_player_and_are_all_translated() -> void:
	var loader := DataLoader.new()
	var notes := PatchNotes.load_from(loader)
	assert_eq(loader.errors.size(), 0)
	assert_eq(notes.unread("", "").size(), 1, "a new player reads the latest update only")
	# E10-66: the welcome is the oldest message, on a date of its own.
	var oldest: Dictionary = notes.messages("")[-1]
	assert_eq(oldest["count"], 1)
	var first: Dictionary = oldest["notes"][0]
	assert_eq(first["kind"], "new")
	assert_eq(first["text_key"], "notes.welcome")
	assert_lt(oldest["date"], "2026-12-01")
	assert_string_starts_with(tr("notes.welcome"), "Bienvenue")
	for group in notes.unread("0000-00-00", ""):
		for note: Dictionary in group["notes"]:
			assert_ne(tr(note["text_key"]), note["text_key"], note["text_key"])


## E10-66: one message per update, and the read state per message.
func test_messages_are_one_per_date_newest_first_with_their_count() -> void:
	var messages := _notes.messages("2026-12-31")
	var dates: Array[String] = []
	for message in messages:
		dates.append(message["date"])
	var sorted := dates.duplicate()
	sorted.sort()
	sorted.reverse()
	assert_eq(dates, sorted)
	for message in messages:
		assert_eq(message["count"], message["notes"].size())
		assert_gt(message["count"], 0)
	assert_eq(_notes.messages("2026-12-01").map(func(m: Dictionary) -> String: return m["date"]).front(),
			"2026-12-01", "newer than the build: hidden")


func test_a_message_is_read_up_to_the_floor_or_one_by_one() -> void:
	var all: Array[String] = []
	for message in _notes.messages("2026-12-31"):
		all.append(message["date"])
	assert_gte(all.size(), 3)
	assert_eq(_notes.unread_dates("2026-11-01", PackedStringArray(), "2026-12-31"),
			all.filter(func(d: String) -> bool: return d > "2026-11-01"))
	var read := PackedStringArray([all[0]])
	assert_false(all[0] in _notes.unread_dates("2026-11-01", read, "2026-12-31"))
	assert_true(all[1] in _notes.unread_dates("2026-11-01", read, "2026-12-31"))


func test_a_player_who_read_nothing_has_only_the_latest_unread() -> void:
	var latest: String = _notes.messages("2026-12-31")[0]["date"]
	assert_eq(_notes.unread_dates("", PackedStringArray(), "2026-12-31"), [latest])
	# After a first read the floor keeps the history read: the update under the newest.
	var floor := _notes.new_player_floor("2026-12-31")
	assert_eq(floor, _notes.messages("2026-12-31")[1]["date"])
	assert_true(_notes.unread_dates(floor, PackedStringArray([latest]), "2026-12-31").is_empty())



## E10-69: plain notes, 25 words at most.
func test_every_shipped_note_is_short() -> void:
	var table := DataLoader.new().load_table("patch_notes")
	assert_gt(table.size(), 20)
	for id: String in table:
		var text := tr(table[id]["text_key"])
		assert_ne(text, table[id]["text_key"], id)
		assert_lte(text.split(" ").size(), 25, id)
