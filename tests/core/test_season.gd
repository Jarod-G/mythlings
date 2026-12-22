extends GutTest
## E10-70: seasons by calendar date, both ends included, over the new year.


func test_christmas_runs_from_the_first_of_december_to_the_first_of_january() -> void:
	var loader := DataLoader.new()
	var season := Season.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())
	for date: String in ["2026-12-01", "2026-12-25", "2026-12-31", "2027-01-01"]:
		assert_eq(season.active(date), "christmas", date)
	for date: String in ["2026-11-30", "2027-01-02", "2026-06-15"]:
		assert_eq(season.active(date), "", date)


func test_a_season_inside_one_year() -> void:
	var season := Season.new(DataLoader.new(),
			{"s": {"id": "s", "start": "06-01", "end": "06-30"}})
	assert_eq(season.active("2026-06-30"), "s")
	assert_eq(season.active("2026-07-01"), "")


func test_a_bad_date_is_reported_and_ignored() -> void:
	var loader := DataLoader.new()
	var season := Season.new(loader, {"s": {"id": "s", "start": "13-01", "end": "6-30"}})
	assert_eq(loader.errors.size(), 1)
	assert_eq(season.active("2026-06-15"), "")
