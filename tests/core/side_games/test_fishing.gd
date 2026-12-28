extends GutTest
## E17-7: "Pêche dans la Brume" (#659).

# 2026-12-07 12:00 UTC, a Monday.
const MONDAY := 1796644800
const DAY := 86400

var _fishing: Fishing
var _state: PlayerState


func before_each() -> void:
	var loader := DataLoader.new()
	_fishing = Fishing.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())
	_state = PlayerState.new_game(MONDAY)


func _day(now := MONDAY) -> String:
	return GameDay.of(now)


func _target(index := 0) -> int:
	return _fishing.gauge(_day(), index)["target"]


func test_the_gauge_goes_up_and_down() -> void:
	var charge: int = _fishing.gauge(_day(), 0)["charge_ms"]
	assert_eq(_fishing.position_at(0), 0)
	assert_eq(_fishing.position_at(charge / 2), 500)
	assert_eq(_fishing.position_at(charge), 1000)
	assert_eq(_fishing.position_at(charge * 3 / 2), 500)
	assert_eq(_fishing.position_at(charge * 2), 0)


func test_precision_decides_the_tier() -> void:
	var gauge := _fishing.gauge(_day(), 0)
	var target: int = gauge["target"]
	assert_eq(_fishing.tier_of(_day(), 0, target), "perfect")
	assert_eq(_fishing.tier_of(_day(), 0, target - gauge["perfect_half"]), "perfect")
	assert_eq(_fishing.tier_of(_day(), 0, target - gauge["perfect_half"] - 1), "good")
	assert_eq(_fishing.tier_of(_day(), 0, target - gauge["good_half"] - 1), "common")
	assert_eq(_fishing.tier_of(_day(), 0, target - gauge["common_half"] - 1), "")


func test_the_fish_comes_from_the_player_the_day_and_the_cast() -> void:
	var first := _fishing.catch_of(_day(), 2, "good", "ana", 1)
	assert_eq(_fishing.catch_of(_day(), 2, "good", "ana", 1), first)
	assert_eq(first["tier"], "good")
	var others := {}
	for i in 40:
		others[_fishing.catch_of(_day(), 2, "good", "player %d" % i, 1)["id"]] = true
	assert_gt(others.size(), 3)


func test_the_odds_grow_in_a_straight_line_and_perfect_helps_the_rarest() -> void:
	assert_eq(_fishing.chances(1, "good"),
			{"common": 750.0, "rare": 210.0, "epic": 35.0, "legendary": 5.0})
	assert_eq(_fishing.chances(20, "good"),
			{"common": 400.0, "rare": 380.0, "epic": 160.0, "legendary": 60.0})
	var middle := _fishing.chances(10, "good")
	assert_almost_eq(middle["rare"], 210.0 + 170.0 * 9.0 / 19.0, 0.001)
	var perfect := _fishing.chances(1, "perfect")
	assert_eq([perfect["epic"], perfect["legendary"], perfect["rare"]], [52.5, 7.5, 210.0])
	assert_eq(perfect["common"], 730.0)


func test_every_catch_gives_experience_and_levels() -> void:
	var result := _fishing.cast(_state, _target(), MONDAY, "ana")
	var caught: Dictionary = result["catch"]
	var xp: int = {"common": 1, "rare": 2, "epic": 4, "legendary": 8}[caught["rarity"]]
	assert_eq(_state.get_fishing_log(), {"xp": xp, "caught": {caught["id"]: 1}})
	assert_true(result["new_fish"])
	assert_eq(_fishing.progress(_state), {"level": 1, "xp": xp, "needed": 6})
	var levels := []
	for i in range(1, 30):
		var next := _fishing.cast(_state, _fishing.gauge(_day(MONDAY + i * DAY), 0)["target"],
				MONDAY + i * DAY, "ana")
		if next["level"] > 0:
			levels.append(next["level"])
	assert_eq(levels.slice(0, 2), [2, 3])


func test_a_catch_pays_and_a_miss_only_costs_the_cast() -> void:
	var result := _fishing.cast(_state, _target(), MONDAY)
	assert_eq(result["errors"], PackedStringArray())
	var caught: Dictionary = result["catch"]
	assert_eq(result["rewards"], {caught["currency"]: caught["amount"]})
	assert_eq(_state.get_currency(caught["currency"]),
			PlayerState.new_game(MONDAY).get_currency(caught["currency"]) + caught["amount"])
	var miss := _fishing.cast(_state, 0 if _target(1) > 500 else 1000, MONDAY)
	assert_eq([miss["tier"], miss["catch"], miss["rewards"]], ["", {}, {}])
	assert_eq(_fishing.view(_state, _day())["casts_left"], _fishing.casts_per_day() - 2)
	assert_eq(_fishing.view(_state, _day())["catches"], [caught["id"]])


func test_a_book_page_is_new_only_once() -> void:
	var seen := {}
	for i in 80:
		var now := MONDAY + i * DAY
		var target: int = _fishing.gauge(_day(now), 0)["target"]
		var result := _fishing.cast(_state, target + 60, now, "ana")
		var page: String = result["catch"].get("page", "")
		if page == "":
			assert_eq(result["page"], "")
		else:
			assert_eq(result["page"], "" if seen.has(page) else page)
			seen[page] = true
	assert_eq(_state.get_book_pages().size(), seen.size())
	assert_gt(seen.size(), 1)


func test_five_casts_a_day_then_a_reset() -> void:
	for i in _fishing.casts_per_day():
		assert_eq(_fishing.cast(_state, 500, MONDAY)["errors"], PackedStringArray())
	assert_ne(_fishing.cast(_state, 500, MONDAY)["errors"], PackedStringArray())
	assert_eq(_fishing.view(_state, _day(MONDAY + DAY))["casts_left"], _fishing.casts_per_day())
	assert_ne(_fishing.cast(_state, 500, MONDAY - DAY)["errors"], PackedStringArray())


func test_a_release_outside_the_gauge_is_refused() -> void:
	assert_ne(_fishing.cast(_state, 1001, MONDAY)["errors"], PackedStringArray())
	assert_eq(_state.get_side_game(Fishing.GAME_ID), {})


## #966: what one cast is worth, in gold (cloth 50, mist thread and awakening shard 300, as the
## garden trades them). Before the story an average player earned 103.5 a cast, and one who only
## ever releases perfectly 300.
const WORTH := {"gold": 1, "cloth": 50, "mist_thread": 300, "awakening_shards": 300}
## An average player's releases, of 100.
const RELEASES := {"perfect": 20, "good": 35, "common": 30, "": 15}


func _worth_of_a_cast(level: int, releases: Dictionary) -> float:
	var table := DataLoader.new().load_table("side_fishing_catches")
	var per_rarity := {}
	var count := {}
	for row: Dictionary in table.values():
		per_rarity[row["rarity"]] = per_rarity.get(row["rarity"], 0) \
				+ row["amount"] * WORTH[row["currency"]]
		count[row["rarity"]] = count.get(row["rarity"], 0) + 1
	var total := 0.0
	for tier: String in releases:
		if tier == "":
			continue
		var odds := _fishing.chances(level, tier)
		for rarity: String in odds:
			total += releases[tier] / 100.0 * odds[rarity] / 1000.0 \
					* per_rarity[rarity] / count[rarity]
	return total


func test_balance_at_the_first_and_last_level() -> void:
	var first := _worth_of_a_cast(1, RELEASES)
	var last := _worth_of_a_cast(20, {"perfect": 100})
	gut.p("worth of a cast: average at 1 %.1f, only perfect at 20 %.1f" % [first, last])
	assert_gt(first, 103.5)
	assert_between(last, 270.0, 300.0)


func test_an_average_player_reaches_the_last_level_in_about_two_months() -> void:
	var rng := Rng.new(966)
	var days := 0
	while _fishing.progress(_state)["level"] < _fishing.level_max() and days < 120:
		var now := MONDAY + days * DAY
		for i in _fishing.casts_per_day():
			var gauge := _fishing.gauge(_day(now), i)
			var roll := rng.int_range(1, 100)
			var off: int = 0 if roll <= 20 else (60 if roll <= 55 else (150 if roll <= 85 else -1))
			var at: int = gauge["target"] + off
			if off < 0:
				at = 0 if gauge["target"] > 500 else 1000
			_fishing.cast(_state, at, now, "ana")
		days += 1
	gut.p("level 20 after %d days" % days)
	assert_between(days, 50, 70)
	assert_eq(_state.get_fishing_log()["caught"].size(), 12)
