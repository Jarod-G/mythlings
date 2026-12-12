extends GutTest
## E16-8: the simulated 45 min profile meets the gear targets of E16-1.


func test_the_casual_profile_reaches_each_gear_rarity_in_time() -> void:
	var simulator := EconomySimulator.load_from(DataLoader.new())
	var casual: Dictionary = simulator.profiles().filter(
			func(profile: Dictionary) -> bool: return profile["id"] == "casual")[0]
	var row := simulator.run_profile(casual)
	assert_eq(row["verdict"], "on_target")
	assert_between(row["rare_day"], 1, 2, "first Rare in the first sessions")
	assert_between(row["epic_day"], 2, 7, "first Epic in week 1")
	assert_between(row["legendary_day"], 14, 40, "first Legendary about month 1")
	assert_between(row["mythic_day"], 31, 90, "first Mythic in month 2 or 3")
	assert_between(row["maxed_day"], 90, 125, "all five Mythic +10 in 3 to 4 months")


func test_without_gear_nothing_is_crafted() -> void:
	var simulator := EconomySimulator.load_from(DataLoader.new())
	simulator.with_gear = false
	var row := simulator.run_profile(simulator.profiles()[0])
	assert_eq(row["rare_day"], 0)
	assert_eq(row["verdict"], "on_target")
