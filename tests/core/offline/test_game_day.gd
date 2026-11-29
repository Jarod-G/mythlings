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
