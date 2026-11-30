extends GutTest
## E6-7a: the Titan of the week: 6 in rotation, 3 attempts a day stacking up to 6, the best score
## of the week and the C4 submission. Open after chapter 1.

const NOW := 1796083200
const DAY := 86400
const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
		["moss_toad", 1, 0], ["tupilaq", 1, 1]]

var loader: DataLoader
var titan: Titan
var campaign: Campaign


func before_all() -> void:
	loader = DataLoader.new()
	titan = Titan.load_from(loader)
	campaign = Campaign.load_from(loader)


func _state(chapter_done := true) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for unit: Array in TEAM:
		data["monsters"][unit[0]] = {"level": 20, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	if chapter_done:
		for id in campaign.region_level_ids("amber_dunes"):
			data["campaign"]["stars"][id] = 1
	return PlayerState.from_dict(data)


func _team() -> Array:
	return TEAM.map(func(unit: Array) -> Dictionary:
		return {"monster_id": unit[0], "row": unit[1], "col": unit[2]})


## Noon UTC of a "YYYY-MM-DD" day.
func _at(day: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(day)) + DAY / 2


# --- week ------------------------------------------------------------------------------

func test_the_week_is_the_iso_week_of_the_game_day() -> void:
	for pair: Array in [["2026-11-28", "2026-W48"], ["2026-11-30", "2026-W49"],
			["2026-12-31", "2026-W53"], ["2027-01-03", "2026-W53"], ["2027-01-04", "2027-W01"],
			["2024-12-30", "2025-W01"]]:
		assert_eq(Titan.week_of(pair[0]), pair[1], pair[0])


func test_six_titans_rotate_one_per_week() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var enemies := DataLoader.new().load_table("enemies")
	var seen := {}
	for i in 6:
		var monday := GameDay.of(_at("2026-11-30") + i * 7 * DAY)
		var sunday := GameDay.of(_at("2026-12-06") + i * 7 * DAY)
		var boss: String = titan.of_day(monday)["boss_id"]
		assert_eq(titan.of_day(sunday)["boss_id"], boss)
		assert_true(enemies[boss]["is_boss"])
		seen[boss] = true
	assert_eq(seen.size(), 6)
	assert_eq(titan.of_day("2027-01-11")["boss_id"], titan.of_day("2026-11-30")["boss_id"])
	assert_eq(titan.of_day("soon"), {})


# --- attempts ---------------------------------------------------------------------------

func test_the_titan_opens_after_chapter_1() -> void:
	var state := _state(false)
	assert_false(titan.is_open(state))
	var before := state.to_dict()
	assert_gt(titan.fight(state, _team(), _at("2026-11-30"))["errors"].size(), 0)
	assert_eq(state.to_dict(), before)
	assert_true(titan.is_open(_state()))


func test_an_attempt_scores_and_builds_the_submission() -> void:
	var state := _state()
	watch_signals(state)
	var now := _at("2026-11-30")
	var result := titan.fight(state, _team(), now)
	assert_eq(result["errors"], PackedStringArray())
	assert_gt(result["score"], 0)
	assert_eq(result["score"], result["log"]["events"][-1]["score"])
	assert_signal_emit_count(state, "changed", 1)
	var progress := state.get_titan()
	progress.erase("tier")  # paid rewards: test_titan_rewards
	assert_eq(progress, {"week": "2026-W49", "attempts": 1, "best": result["score"],
			"stock": 2, "stock_day": "2026-11-30", "ranked_week": ""})
	assert_eq(result["submission"], {"mode": "titan_free", "period": "2026-W49",
			"score": result["score"], "team": result["input"]["teams"]["player"],
			"team_power": result["submission"]["team_power"], "attempts": 1,
			"seed": result["input"]["seed"]})
	assert_gt(result["submission"]["team_power"], 0)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_attempts_stack_up_to_six() -> void:
	var state := _state()
	assert_eq(titan.attempts_left(state, "2026-11-30"), 3)
	titan.fight(state, _team(), _at("2026-11-30"))
	assert_eq(titan.attempts_left(state, "2026-11-30"), 2)
	assert_eq(titan.attempts_left(state, "2026-12-01"), 5)
	assert_eq(titan.attempts_left(state, "2026-12-02"), 6)
	assert_eq(titan.attempts_left(state, "2027-03-01"), 6)
	for i in 2:
		titan.fight(state, _team(), _at("2026-11-30"))
	var before := state.to_dict()
	assert_gt(titan.fight(state, _team(), _at("2026-11-30"))["errors"].size(), 0)
	assert_gt(titan.fight(state, _team(), _at("2026-11-29"))["errors"].size(), 0, "clock back")
	assert_eq(state.to_dict(), before)


func test_the_best_score_and_attempt_count_belong_to_the_week() -> void:
	var state := _state()
	var first := titan.fight(state, _team(), _at("2026-11-30"))
	var second := titan.fight(state, _team(), _at("2026-12-01"))
	assert_eq(second["submission"]["attempts"], 2)
	assert_eq(state.get_titan()["best"], maxi(first["score"], second["score"]))
	var next := titan.fight(state, _team(), _at("2026-12-07"))
	assert_eq(next["submission"]["attempts"], 1)
	assert_eq(state.get_titan()["best"], next["score"])


func test_a_team_needs_five_owned_monsters() -> void:
	var state := _state()
	var unowned := _team()
	unowned[0] = {"monster_id": "nobody", "row": 0, "col": 0}
	var before := state.to_dict()
	for team: Array in [_team().slice(0, 4), unowned]:
		assert_gt(titan.fight(state, team, _at("2026-11-30"))["errors"].size(), 0)
	assert_eq(state.to_dict(), before)


func test_bad_attempts_are_refused_by_the_state() -> void:
	var state := _state()
	var before := state.to_dict()
	assert_false(state.record_titan_attempt("2026-49", "2026-11-30", 1, 2, NOW))
	assert_false(state.record_titan_attempt("2026-W49", "today", 1, 2, NOW))
	assert_false(state.record_titan_attempt("2026-W49", "2026-11-30", -1, 2, NOW))
	assert_false(state.record_titan_attempt("2026-W49", "2026-11-30", 1, -1, NOW))
	assert_eq(state.to_dict(), before)


func test_every_titan_has_its_element() -> void:
	var titan := Titan.load_from(DataLoader.new())
	assert_eq(titan.boss_element("cinder_titan"), "flame")
	assert_eq(titan.boss_element("titan_tide"), "tide")
	assert_eq(titan.boss_element("nobody"), "")
