class_name Reminders
extends RefCounted
## Which local reminders to plan, and when (#749). At most one per local day, never from 21:00 to
## 9:00 phone time: a reminder moves to the next free morning, or is dropped when it would no longer
## be true there (the Titan's last evening). Times are Unix seconds; `utc_offset` is the phone's.

const CHEST := "chest"
const GARDEN := "garden"
const TITAN := "titan"
## In priority order: the Titan's has a date, the others stay true.
const KINDS: Array[String] = [TITAN, CHEST, GARDEN]
const MORNING_HOUR := 9
const NIGHT_HOUR := 21
const TITAN_HOUR := 18
const HOUR_SECONDS := 3600
const DAY_SECONDS := 86400


## When each thing will be ready after `now`: {kind: time}, without the kinds that have nothing to
## tell (not started, or ready already: the player saw it).
static func ready_times(state: PlayerState, now: int, utc_offset: int, expeditions: Expeditions,
		garden: Garden, titan: Titan) -> Dictionary:
	var times := {}
	var full := state.get_expeditions_last_collected_at() \
			+ roundi(expeditions.max_hours * HOUR_SECONDS)
	if full > now and not expeditions.bench(state).is_empty():
		times[CHEST] = full
	var soonest := 0
	for plot: Dictionary in garden.view(state, now):
		var left: int = plot["ready_in"]
		if left > 0 and (soonest == 0 or left < soonest):
			soonest = left
	if soonest > 0:
		times[GARDEN] = now + soonest
	var evening := _titan_evening(state, now, utc_offset, titan)
	if evening > now:
		times[TITAN] = evening
	return times


## [{kind, at}], earliest first. `times` as from `ready_times`, `enabled` the kinds the player wants,
## `shown_day` the local day (`day_of`) a reminder was last shown.
static func plan(times: Dictionary, utc_offset: int, enabled: Array, shown_day := -1) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var taken := [shown_day]
	for kind in KINDS:
		if not kind in enabled or not times.has(kind):
			continue
		var at := _daytime(times[kind], utc_offset)
		while day_of(at, utc_offset) in taken:
			at = _morning(day_of(at, utc_offset) + 1, utc_offset)
		if kind == TITAN and day_of(at, utc_offset) != day_of(times[kind], utc_offset):
			continue
		taken.append(day_of(at, utc_offset))
		result.append({"kind": kind, "at": at})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	return result


## The local calendar day of `at`, counted from 1970.
static func day_of(at: int, utc_offset: int) -> int:
	return floori((at + utc_offset) / float(DAY_SECONDS))


static func _morning(day: int, utc_offset: int) -> int:
	return day * DAY_SECONDS + MORNING_HOUR * HOUR_SECONDS - utc_offset


## `at`, or the next morning when it falls in the night.
static func _daytime(at: int, utc_offset: int) -> int:
	var day := day_of(at, utc_offset)
	var seconds := at + utc_offset - day * DAY_SECONDS
	if seconds < MORNING_HOUR * HOUR_SECONDS:
		return _morning(day, utc_offset)
	if seconds >= NIGHT_HOUR * HOUR_SECONDS:
		return _morning(day + 1, utc_offset)
	return at


## The evening of the Sunday that ends the Titan week of `now`, 0 when the Titan is closed to the
## player or no attempt would be left that day.
static func _titan_evening(state: PlayerState, now: int, utc_offset: int, titan: Titan) -> int:
	if not titan.is_open(state):
		return 0
	var today := Time.get_unix_time_from_datetime_string(GameDay.of(now))
	var weekday: int = Time.get_datetime_dict_from_unix_time(today)["weekday"]  # Sunday is 0
	var sunday := today + posmod(-weekday, 7) * DAY_SECONDS
	if titan.attempts_left(state, Time.get_date_string_from_unix_time(sunday)) <= 0:
		return 0
	return sunday + TITAN_HOUR * HOUR_SECONDS - utc_offset
