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


## A strike, and the fish landed when one is hooked: the result of the landing, or of the miss.
func _cast(reaction_ms: int, now: int, player_id := "") -> Dictionary:
	var hooked := _fishing.strike(_state, reaction_ms, now, player_id)
	if not hooked["errors"].is_empty() or hooked["catch"].is_empty():
		hooked.merge({"rewards": {}, "xp": 0, "page": "", "new_fish": false, "level": 0})
		return hooked
	return _fishing.land(_state, hooked, now)


## A strike in the good window.
const GOOD_MS := 600


func test_the_strike_time_decides_the_tier() -> void:
	assert_eq(_fishing.tier_of(-1), "", "too early")
	assert_eq(_fishing.tier_of(0), "perfect")
	assert_eq(_fishing.tier_of(400), "perfect")
	assert_eq(_fishing.tier_of(401), "good")
	assert_eq(_fishing.tier_of(801), "common")
	assert_eq(_fishing.tier_of(_fishing.strike_window_ms()), "common")
	assert_eq(_fishing.tier_of(_fishing.strike_window_ms() + 1), "", "too late")


func test_the_bite_comes_after_a_wait_of_its_own() -> void:
	var delays := {}
	for i in _fishing.casts_per_day():
		var delay := _fishing.bite_delay_ms(_day(), i)
		assert_between(delay, 1500, 3500)
		assert_eq(_fishing.bite_delay_ms(_day(), i), delay)
		delays[delay] = true
	assert_gt(delays.size(), 2)
	assert_eq(_fishing.catalogue().size(), 12)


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
	var result := _cast(0, MONDAY, "ana")
	var caught: Dictionary = result["catch"]
	var xp: int = {"common": 1, "rare": 2, "epic": 4, "legendary": 8}[caught["rarity"]]
	assert_eq(_state.get_fishing_log(), {"xp": xp, "caught": {caught["id"]: 1}})
	assert_true(result["new_fish"])
	assert_eq(_fishing.progress(_state), {"level": 1, "xp": xp, "needed": 6})
	var levels := []
	for i in range(1, 30):
		var next := _cast(0, MONDAY + i * DAY, "ana")
		if next["level"] > 0:
			levels.append(next["level"])
	assert_eq(levels.slice(0, 2), [2, 3])


func test_a_catch_pays_and_a_miss_only_costs_the_cast() -> void:
	var result := _cast(0, MONDAY)
	assert_eq(result["errors"], PackedStringArray())
	var caught: Dictionary = result["catch"]
	assert_eq(result["rewards"], {caught["currency"]: caught["amount"]})
	assert_eq(_state.get_currency(caught["currency"]),
			PlayerState.new_game(MONDAY).get_currency(caught["currency"]) + caught["amount"])
	var miss := _cast(-1, MONDAY)
	assert_eq([miss["tier"], miss["catch"], miss["rewards"]], ["", {}, {}])
	assert_eq(_fishing.view(_state, _day())["casts_left"], _fishing.casts_per_day() - 2)
	assert_eq(_fishing.view(_state, _day())["catches"], [caught["id"]])


func test_a_book_page_is_new_only_once() -> void:
	var seen := {}
	for i in 80:
		var now := MONDAY + i * DAY
		var result := _cast(GOOD_MS, now, "ana")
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
		assert_eq(_cast(GOOD_MS, MONDAY)["errors"], PackedStringArray())
	assert_ne(_cast(GOOD_MS, MONDAY)["errors"], PackedStringArray())
	assert_eq(_fishing.view(_state, _day(MONDAY + DAY))["casts_left"], _fishing.casts_per_day())
	assert_ne(_cast(GOOD_MS, MONDAY - DAY)["errors"], PackedStringArray())


## #966: what one cast is worth, in gold (cloth 50, mist thread and awakening shard 300, as the
## garden trades them). Before the story an average player earned 103.5 a cast, and one who only
## ever strikes perfectly 300.
const WORTH := {"gold": 1, "cloth": 50, "mist_thread": 300, "awakening_shards": 300}
## An average player's strikes, of 100.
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
	# Only the fish landed on the bar pay (#994).
	var wins := EconomySimulator.load_from(DataLoader.new()).fishing_win_rates()
	for tier: String in releases:
		if tier == "":
			continue
		var odds := _fishing.chances(level, tier)
		for rarity: String in odds:
			total += releases[tier] / 100.0 * odds[rarity] / 1000.0 * wins[rarity] \
					* per_rarity[rarity] / count[rarity]
	return total


func test_balance_at_the_first_and_last_level() -> void:
	var first := _worth_of_a_cast(1, RELEASES)
	var last := _worth_of_a_cast(20, {"perfect": 100})
	gut.p("worth of a cast: average at 1 %.1f, only perfect at 20 %.1f" % [first, last])
	assert_gt(first, 98.0)
	assert_between(last, 260.0, 300.0)


func test_an_average_player_reaches_the_last_level_in_about_two_months() -> void:
	var rng := Rng.new(966)
	var days := 0
	while _fishing.progress(_state)["level"] < _fishing.level_max() and days < 120:
		var now := MONDAY + days * DAY
		for i in _fishing.casts_per_day():
			var roll := rng.int_range(1, 100)
			var at: int = 200 if roll <= 20 else (600 if roll <= 55 else (1200 if roll <= 85 else 2000))
			_cast(at, now, "ana")
		days += 1
	gut.p("level 20 after %d days" % days)
	assert_between(days, 50, 70)
	assert_eq(_state.get_fishing_log()["caught"].size(), 12)


func test_the_catch_is_paid_only_once_landed() -> void:
	var currencies: Dictionary = _state.to_dict()["currencies"]
	var hooked := _fishing.strike(_state, GOOD_MS, MONDAY, "ana")
	assert_false(hooked["catch"].is_empty())
	assert_eq(_fishing.view(_state, _day())["casts_left"], _fishing.casts_per_day() - 1,
			"spent at the strike: an escape or a leave cannot be retried")
	assert_eq(_state.to_dict()["currencies"], currencies)
	assert_eq(_state.get_fishing_log()["caught"], {})
	var landed := _fishing.land(_state, hooked, MONDAY)
	assert_eq(landed["errors"], PackedStringArray())
	assert_ne(_state.to_dict()["currencies"], currencies)
	assert_false(_fishing.land(_state, hooked, MONDAY)["errors"].is_empty(), "once")
