extends GutTest
## Reminder rules with a fixed clock (#749).

const DAY := Reminders.DAY_SECONDS
const HOUR := Reminders.HOUR_SECONDS
## 2026-12-21, a Monday, 00:00 UTC.
const MONDAY := 1797811200
const ALL := ["titan", "chest", "garden"]
const PATH := "user://test_reminders.cfg"


func before_each() -> void:
	DirAccess.remove_absolute(PATH)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


func _at(plan: Array, kind: String) -> int:
	for entry: Dictionary in plan:
		if entry["kind"] == kind:
			return entry["at"]
	return -1


func test_a_daytime_reminder_keeps_its_time() -> void:
	var plan := Reminders.plan({"chest": MONDAY + 14 * HOUR}, 0, ALL)
	assert_eq(plan, [{"kind": "chest", "at": MONDAY + 14 * HOUR}] as Array[Dictionary])


func test_the_night_waits_for_the_morning_of_the_phone() -> void:
	# 22:00 local with a one hour offset: 9:00 local the next day is 8:00 UTC.
	assert_eq(_at(Reminders.plan({"chest": MONDAY + 21 * HOUR}, HOUR, ALL), "chest"),
			MONDAY + DAY + 8 * HOUR)
	assert_eq(_at(Reminders.plan({"chest": MONDAY + 3 * HOUR}, 0, ALL), "chest"),
			MONDAY + 9 * HOUR)


func test_one_a_day_the_others_move_to_the_next_morning() -> void:
	var plan := Reminders.plan({"chest": MONDAY + 10 * HOUR, "garden": MONDAY + 11 * HOUR}, 0, ALL)
	assert_eq(_at(plan, "chest"), MONDAY + 10 * HOUR)
	assert_eq(_at(plan, "garden"), MONDAY + DAY + 9 * HOUR)


func test_a_day_already_told_is_left_alone() -> void:
	var today := Reminders.day_of(MONDAY + 10 * HOUR, 0)
	var plan := Reminders.plan({"chest": MONDAY + 10 * HOUR}, 0, ALL, today)
	assert_eq(_at(plan, "chest"), MONDAY + DAY + 9 * HOUR)


func test_the_titan_goes_first_and_is_dropped_rather_than_moved() -> void:
	var plan := Reminders.plan({"chest": MONDAY + 10 * HOUR, "titan": MONDAY + 18 * HOUR}, 0, ALL)
	assert_eq(_at(plan, "titan"), MONDAY + 18 * HOUR)
	assert_eq(_at(plan, "chest"), MONDAY + DAY + 9 * HOUR)
	var today := Reminders.day_of(MONDAY + 18 * HOUR, 0)
	assert_eq(Reminders.plan({"titan": MONDAY + 18 * HOUR}, 0, ALL, today).size(), 0)


func test_only_the_wanted_kinds() -> void:
	assert_eq(Reminders.plan({"chest": MONDAY + 10 * HOUR}, 0, []).size(), 0)


func test_the_times_of_a_game() -> void:
	var loader := DataLoader.new()
	var expeditions := Expeditions.load_from(loader)
	var garden := Garden.load_from(loader)
	var titan := Titan.load_from(loader)
	var now := MONDAY + 12 * HOUR
	var data := PlayerState.new_game(now).to_dict()
	data["monsters"]["ember_fox"] = {"level": 1, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": now}
	var times := Reminders.ready_times(PlayerState.from_dict(data), now, 0, expeditions, garden,
			titan)
	assert_eq(times["chest"], now + roundi(expeditions.max_hours * HOUR))
	assert_false(times.has("garden"), "nothing planted")
	assert_false(times.has("titan"), "closed to a new player")


func test_the_store_is_off_at_first_and_remembers_what_was_shown() -> void:
	var store := ReminderStore.new(PATH)
	assert_false(store.is_on())
	assert_eq(store.enabled_kinds(), [])
	store.set_on(true)
	store.set_kind_on("garden", false)
	assert_eq(store.enabled_kinds(), ["titan", "chest"])
	store.set_planned([{"kind": "chest", "at": MONDAY}, {"kind": "titan", "at": MONDAY + 3 * DAY}])
	assert_eq(store.close_plan(MONDAY + HOUR, 0), Reminders.day_of(MONDAY, 0))
	assert_eq(store.close_plan(MONDAY + 4 * DAY, 0), Reminders.day_of(MONDAY, 0), "cancelled")


func test_without_the_plugin_nothing_happens() -> void:
	var plugin := ReminderPlugin.new()
	assert_false(plugin.is_available())
	assert_false(plugin.has_permission())
	assert_false(plugin.schedule(1, MONDAY, "a", "b", "home"))
	assert_eq(plugin.take_screen(), "")


func test_the_titan_reminds_on_its_last_evening_at_18h_of_the_phone() -> void:
	var loader := DataLoader.new()
	var campaign := Campaign.load_from(loader)
	var data := PlayerState.new_game(MONDAY).to_dict()
	for id in campaign.region_level_ids("amber_dunes"):
		data["campaign"]["stars"][id] = 1
	var times := Reminders.ready_times(PlayerState.from_dict(data), MONDAY + 12 * HOUR, HOUR,
			Expeditions.load_from(loader), Garden.load_from(loader), Titan.load_from(loader))
	assert_eq(times["titan"], MONDAY + 6 * DAY + 17 * HOUR)
	assert_eq(Time.get_datetime_dict_from_unix_time(times["titan"])["weekday"], 0, "a Sunday")
