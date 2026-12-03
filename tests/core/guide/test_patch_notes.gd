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
	var latest := notes.unread("", "")
	assert_eq(latest.size(), 1, "a new player reads the latest update only")
	var first: Dictionary = latest[0]["notes"][0]
	assert_eq(first["kind"], "new")
	assert_eq(first["text_key"], "notes.welcome")
	assert_string_starts_with(tr("notes.welcome"), "Bienvenue")
	for group in notes.unread("0000-00-00", ""):
		for note: Dictionary in group["notes"]:
			assert_ne(tr(note["text_key"]), note["text_key"], note["text_key"])
