extends GutTest
## #994: the fight on the bar.

var _fishing: Fishing


func before_each() -> void:
	var loader := DataLoader.new()
	_fishing = Fishing.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())


func _bar(rarity: String, seed_value := 1, level := 1, tier := "common") -> FishingBar:
	return _fishing.bar({"catch": {"rarity": rarity}, "fishing_level": level, "tier": tier,
			"seed": seed_value})


## Plays up to a minute, tapping under the middle of the zone when `holds`.
func _play(bar: FishingBar, holds: bool) -> FishingBar.Result:
	for i in 3600:
		if holds and bar.marker() < bar.zone_center() and bar.velocity() <= 0.0:
			bar.tap()
		bar.step()
		if bar.result() != FishingBar.Result.NONE:
			break
	return bar.result()


func test_a_player_who_holds_the_zone_lands_every_rarity() -> void:
	for rarity in Fishing.RARITIES:
		for seed_value in 20:
			assert_eq(_play(_bar(rarity, seed_value), true), FishingBar.Result.WON,
					"%s seed %d" % [rarity, seed_value])


func test_a_player_who_never_taps_loses_every_rarity() -> void:
	for rarity in Fishing.RARITIES:
		for seed_value in 20:
			assert_eq(_play(_bar(rarity, seed_value, 20, "perfect"), false), FishingBar.Result.LOST,
					"%s seed %d" % [rarity, seed_value])


func test_the_same_seed_gives_the_same_path() -> void:
	var first := _bar("epic", 7)
	var second := _bar("epic", 7)
	var other := _bar("epic", 8)
	var paths := [[], [], []]
	for i in 600:
		for bar: FishingBar in [first, second, other]:
			bar.step()
		paths[0].append(first.zone_center())
		paths[1].append(second.zone_center())
		paths[2].append(other.zone_center())
	assert_eq(paths[0], paths[1])
	assert_ne(paths[0], paths[2])


func test_the_level_widens_the_zone_and_the_rarity_narrows_it() -> void:
	assert_almost_eq(_fishing.zone_size("common", 1), 0.4, 0.0001)
	assert_almost_eq(_fishing.zone_size("common", _fishing.level_max()), 0.52, 0.0001)
	assert_lt(_fishing.zone_size("legendary", 1), _fishing.zone_size("epic", 1))


func test_the_strike_tier_sets_the_gauge_and_it_holds_at_first() -> void:
	assert_almost_eq(_bar("rare", 1, 1, "perfect").gauge(), 0.4, 0.0001)
	assert_almost_eq(_bar("rare", 1, 1, "good").gauge(), 0.3, 0.0001)
	var bar := _bar("legendary")
	var start := bar.gauge()
	# The marker falls out of the zone: no drain during the first 1.1 s.
	for i in 60:
		bar.step()
		assert_gte(bar.gauge(), start)


func test_advance_takes_fixed_steps() -> void:
	var stepped := _bar("rare", 3)
	var advanced := _bar("rare", 3)
	for i in 120:
		stepped.step()
	for i in 20:
		advanced.advance(FishingBar.STEP * 6.0 + 0.000001)
	assert_almost_eq(advanced.marker(), stepped.marker(), 0.000001)


## The day's income, fishing included, against the one before the bar (every fish paid, the rare at
## 150 gold and the legendary at 5 shards).
func test_the_bar_keeps_the_daily_income_within_five_percent() -> void:
	var loader := DataLoader.new()
	var catches := loader.load_table("side_fishing_catches").duplicate(true)
	for row: Dictionary in catches.values():
		if row["rarity"] == "rare":
			row["amount"] = 150
		elif row["rarity"] == "legendary":
			row["amount"] = 5
	var before := Fishing.new(loader, loader.load_table("side_fishing"), catches,
			loader.load_table("side_fishing_rarities"), loader.load_table("economy"))
	var simulator := EconomySimulator.load_from(loader)
	var all := {"common": 1.0, "rare": 1.0, "epic": 1.0, "legendary": 1.0}
	var floor_of := simulator.daily_floor()
	for level: int in [1, 10, _fishing.level_max()]:
		var old := before.expected_daily(level, all)
		var new := _fishing.expected_daily(level, simulator.fishing_win_rates())
		for currency: String in old:
			var day: float = floor_of[currency] + old[currency]
			var change: float = (new.get(currency, 0.0) - old[currency]) / day * 100.0
			gut.p("level %d %s: %.1f -> %.1f a day, %+.1f %%" % [level, currency, old[currency],
					new.get(currency, 0.0), change])
			assert_between(change, -5.0, 5.0, "level %d %s" % [level, currency])
