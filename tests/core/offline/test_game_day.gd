extends GutTest
## C3 §1: the game day is the Europe/Paris date, with the reset at 04:00.


func _at(text: String) -> String:
	return GameDay.of(Time.get_unix_time_from_datetime_string(text))


func test_winter_reset_is_at_03_00_utc() -> void:
	assert_eq(_at("2026-11-29T02:59:59"), "2026-11-28")
	assert_eq(_at("2026-11-29T03:00:00"), "2026-11-29")


func test_summer_reset_is_at_02_00_utc() -> void:
	assert_eq(_at("2026-07-14T01:59:59"), "2026-07-13")
	assert_eq(_at("2026-07-14T02:00:00"), "2026-07-14")


func test_reset_on_the_switch_days() -> void:
	# 2026: summer time from 29 March to 25 October.
	assert_eq(_at("2026-03-29T01:59:59"), "2026-03-28")
	assert_eq(_at("2026-03-29T02:00:00"), "2026-03-29")
	assert_eq(_at("2026-10-25T02:59:59"), "2026-10-24")
	assert_eq(_at("2026-10-25T03:00:00"), "2026-10-25")


func _next(text: String, weekly := false) -> String:
	var now := Time.get_unix_time_from_datetime_string(text)
	return Time.get_datetime_string_from_unix_time(GameDay.next_reset(now, weekly))


func test_next_reset_is_the_coming_04_00_in_paris() -> void:
	assert_eq(_next("2026-11-29T02:59:59"), "2026-11-29T03:00:00")
	assert_eq(_next("2026-11-29T03:00:00"), "2026-11-30T03:00:00")
	assert_eq(_next("2026-03-28T12:00:00"), "2026-03-29T02:00:00")
	assert_eq(_next("2026-10-24T12:00:00"), "2026-10-25T03:00:00")


func test_next_weekly_reset_is_the_coming_monday() -> void:
	# 2026-11-30 is a Monday.
	assert_eq(_next("2026-11-29T12:00:00", true), "2026-11-30T03:00:00")
	assert_eq(_next("2026-11-30T02:59:59", true), "2026-11-30T03:00:00")
	assert_eq(_next("2026-11-30T03:00:00", true), "2026-12-07T03:00:00")
