extends GutTest
## E4-9: the Storyteller Rank and campaign chapter that open each game mode (GDD §2), from data.

var loader: DataLoader
var rules: UnlockRules


func before_each() -> void:
	loader = DataLoader.new()
	rules = UnlockRules.load_from(loader)


## The modes open for a Storyteller of `rank` who finished `chapters` campaign chapters.
func _open(rank: int, chapters: int) -> Array:
	return Array(rules.modes()).filter(
			func(mode: String) -> bool: return rules.is_unlocked(mode, rank, chapters))


func test_the_data_holds_the_gdd_thresholds() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var thresholds := {}
	for mode in rules.modes():
		thresholds[mode] = [rules.required_rank(mode), rules.required_chapter(mode)]
	assert_eq(thresholds, {
		"campaign": [0, 0], "expeditions": [0, 0], "quests": [3, 0], "well": [5, 0],
		"echo": [10, 0], "titan": [0, 1], "balanced": [0, 3], "seasonal_well": [0, 3],
	})


func test_modes_open_as_the_rank_grows() -> void:
	assert_eq(_open(1, 0), ["campaign", "expeditions"])
	assert_eq(_open(2, 0), ["campaign", "expeditions"])
	assert_eq(_open(3, 0), ["campaign", "expeditions", "quests"])
	assert_eq(_open(5, 0), ["campaign", "expeditions", "quests", "well"])
	assert_eq(_open(10, 0), ["campaign", "expeditions", "quests", "well", "echo"])


func test_chapter_modes_need_the_chapter_whatever_the_rank() -> void:
	assert_false(rules.is_unlocked("titan", 60, 0))
	assert_true(rules.is_unlocked("titan", 1, 1))
	assert_false(rules.is_unlocked("balanced", 60, 2))
	assert_true(rules.is_unlocked("balanced", 1, 3))
	assert_true(rules.is_unlocked("seasonal_well", 1, 3))


func test_an_unknown_mode_stays_locked() -> void:
	assert_false(rules.is_unlocked("arena", 60, 6))
	assert_eq([rules.required_rank("arena"), rules.required_chapter("arena")], [0, 0])


func test_both_conditions_of_a_row_apply() -> void:
	var table := {"mix": {"id": "mix", "rank": 4, "chapter": 2}}
	var mixed := UnlockRules.new(loader, table)
	assert_false(mixed.is_unlocked("mix", 4, 1))
	assert_false(mixed.is_unlocked("mix", 3, 2))
	assert_true(mixed.is_unlocked("mix", 4, 2))


func test_bad_rows_are_reported_and_stay_locked() -> void:
	var table := {
		"low_rank": {"id": "low_rank", "rank": -1, "chapter": 0},
		"low_chapter": {"id": "low_chapter", "rank": 0, "chapter": -1},
	}
	var bad := UnlockRules.new(loader, table)
	assert_eq(loader.errors.size(), 2, "%s" % [loader.errors])
	assert_false(bad.is_unlocked("low_rank", 60, 6))
