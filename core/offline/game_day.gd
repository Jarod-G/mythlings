class_name GameDay
extends RefCounted
## The game day of an instant (C3 §1): its Europe/Paris date, the day starting at 04:00.
## Summer time follows the EU rule: from the last Sunday of March to the last Sunday of October,
## switching at 01:00 UTC.

const RESET_SECONDS := 4 * 3600
const WINTER_OFFSET := 3600
const SUMMER_OFFSET := 2 * 3600
const SWITCH_SECONDS := 3600


## "YYYY-MM-DD" for the Unix time `now`.
static func of(now: int) -> String:
	# The offset of `now` itself, so the reset stays at 04:00 on the switch days too (C4 §1).
	return Time.get_date_string_from_unix_time(now + _paris_offset(now) - RESET_SECONDS)


## The Unix time of the first daily reset after `now`, or of the first Monday one when `weekly`.
static func next_reset(now: int, weekly := false) -> int:
	var date := Time.get_unix_time_from_datetime_string(of(now))
	var days := 1
	if weekly:
		var weekday: int = Time.get_datetime_dict_from_unix_time(date)["weekday"]  # Sunday is 0
		days = posmod(-weekday, 7) + 1
	var local: int = date + days * 86400 + RESET_SECONDS
	# 04:00 is after the switch hour, so the offset an hour before it is the one at the reset.
	return local - _paris_offset(local - WINTER_OFFSET)


static func _paris_offset(instant: int) -> int:
	var year: int = Time.get_datetime_dict_from_unix_time(instant)["year"]
	if instant >= _switch_time(year, 3) and instant < _switch_time(year, 10):
		return SUMMER_OFFSET
	return WINTER_OFFSET


## 01:00 UTC on the last Sunday of `month` (March or October, both 31 days long).
static func _switch_time(year: int, month: int) -> int:
	var last := Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": 31})
	var weekday: int = Time.get_datetime_dict_from_unix_time(last)["weekday"]  # Sunday is 0
	return last - weekday * 86400 + SWITCH_SECONDS
