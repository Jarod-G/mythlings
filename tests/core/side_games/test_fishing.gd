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


func test_the_same_cast_gives_the_same_item_to_everyone() -> void:
	for tier: String in Fishing.TIERS:
		assert_eq(_fishing.catch_of(_day(), 2, tier), _fishing.catch_of(_day(), 2, tier))
		assert_eq(_fishing.catch_of(_day(), 2, tier)["tier"], tier)
	var other := PlayerState.new_game(MONDAY)
	assert_eq(_fishing.cast(other, _target(), MONDAY), _fishing.cast(_state, _target(), MONDAY))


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
	for i in 40:
		var now := MONDAY + i * DAY
		var target: int = _fishing.gauge(_day(now), 0)["target"]
		var result := _fishing.cast(_state, target + 60, now)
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
