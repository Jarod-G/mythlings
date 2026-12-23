extends GutTest
## E4-2: XP curve 100 × 1.12^n, level-up paid in XP + gold, level cap 30 + 2 per week up to 60,
## Storyteller Rank kept in PlayerState (C3). Max level = min(weekly cap, 10 + rank); wins give Storyteller XP. Every value is in balance.csv.

const EXAMPLE_PATH := "res://tests/fixtures/player/c3_example_state.json"
const FIXTURE := "res://tests/fixtures/progression/balance.csv"
const NOW := 1796083200

var loader: DataLoader
var leveling: Leveling
var state: PlayerState


func before_each() -> void:
	loader = DataLoader.new()
	leveling = Leveling.load_from(loader)
	leveling.souls_base = 100.0  # pinned: the tests count from this curve, not from the tuned data
	leveling.souls_growth = 1.12
	leveling.gold_base = 20.0
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EXAMPLE_PATH))
	parsed["currencies"]["souls"] = 340  # the pool the tests below count from
	state = PlayerState.from_dict(parsed)
	assert_not_null(state)


func _fixture_leveling() -> Leveling:
	return Leveling.new(loader, loader.parse_file(FIXTURE, DataLoader.SCHEMAS["balance"]))


func _assert_still_valid() -> void:
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


# --- formulas ----------------------------------------------------------------------

func test_souls_curve_is_100_times_1_12_power_n() -> void:
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(leveling.souls_to_next(1), 112)
	assert_eq(leveling.souls_to_next(10), 311)  # 100 × 1.12^10 = 310.58
	assert_eq(leveling.souls_to_next(59), roundi(100 * pow(1.12, 59)))


func test_nothing_is_needed_past_the_last_level() -> void:
	assert_eq(leveling.souls_to_next(PlayerState.LEVEL_MAX), 0)
	assert_eq(leveling.gold_to_next(PlayerState.LEVEL_MAX), 0)


func test_gold_cost_grows_with_the_level() -> void:
	assert_eq(leveling.gold_to_next(1), 23)  # 20 × 1.136 (retuned on #371)
	assert_gt(leveling.gold_to_next(30), leveling.gold_to_next(29))


func test_level_cap_is_30_plus_2_per_week_up_to_60() -> void:
	assert_eq(leveling.level_cap(0), 30)
	assert_eq(leveling.level_cap(5), 40)
	assert_eq(leveling.level_cap(15), 60)
	assert_eq(leveling.level_cap(100), 60)
	assert_eq(leveling.level_cap(-3), 30, "a clock before launch gives the launch cap")


func test_formulas_come_from_data() -> void:
	var other := _fixture_leveling()
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(other.souls_to_next(3), 80)  # 10 × 2^3
	assert_eq(other.gold_to_next(3), 135)  # 5 × 3^3
	assert_eq(other.level_cap(2), 6)  # 4 + 1 × 2
	assert_eq(other.rank_level_cap(7), 9)  # 2 + 7
	assert_eq(other.rank_xp_to_next(7), 50)  # 50 × 1^7


func test_missing_values_are_errors() -> void:
	Leveling.new(loader, {})
	for id: String in Leveling.BALANCE_IDS.values():
		assert_true(Array(loader.errors).any(func(e: String) -> bool: return e.contains(id)), id)


func test_max_level_is_the_lower_of_weekly_cap_and_rank_cap() -> void:
	assert_eq(leveling.rank_level_cap(1), 11)
	assert_eq(leveling.max_level(30, 3), 13, "rank cap is lower")
	assert_eq(leveling.max_level(30, 40), 30, "weekly cap is lower")
	assert_eq(leveling.max_level(60, 80), 60, "never past the last level")


# --- monster XP and level-up ---------------------------------------------------------

func test_souls_are_added_to_the_pool() -> void:
	watch_signals(state)
	assert_true(state.add_souls(100, NOW))
	assert_eq(state.get_currency("souls"), 440)
	assert_signal_emitted(state, "changed")
	assert_eq(state.get_updated_at(), NOW)
	_assert_still_valid()


func test_souls_need_a_positive_amount() -> void:
	watch_signals(state)
	assert_false(state.add_souls(0, NOW))
	assert_false(state.add_souls(-5, NOW))
	assert_eq(state.get_currency("souls"), 340)
	assert_signal_not_emitted(state, "changed")


func test_level_up_spends_xp_and_gold() -> void:
	# ember_fox: level 12, 340 XP; 12 -> 13 needs 390 XP and the gold of the curve. Rank 3 allows level 13.
	state.add_souls(60, NOW)
	assert_eq(state.level_up("ember_fox", leveling, 30, NOW), PackedStringArray())
	var fox := state.get_monster("ember_fox")
	assert_eq([fox["level"], state.get_currency("souls")], [13, 10])
	assert_eq(state.get_currency("gold"), 1250 - leveling.gold_to_next(12))
	_assert_still_valid()


func test_level_up_needs_enough_xp() -> void:
	var errors := state.level_up("ember_fox", leveling, 30, NOW)
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "souls")
	assert_eq(state.get_monster("ember_fox")["level"], 12)
	assert_eq(state.get_currency("gold"), 1250)


func test_level_up_needs_enough_gold() -> void:
	var data := state.to_dict()
	data["currencies"]["gold"] = 10
	state = PlayerState.from_dict(data)
	state.add_souls(60, NOW)
	var errors := state.level_up("ember_fox", leveling, 30, NOW)
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "gold")
	assert_eq(state.get_monster("ember_fox")["level"], 12)
	assert_eq(state.get_currency("souls"), 400)


func test_no_monster_goes_past_the_level_cap() -> void:
	state.add_souls(10_000, NOW)
	var errors := state.level_up("ember_fox", leveling, 12, NOW)
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "cap")
	assert_eq(state.get_monster("ember_fox")["level"], 12)


func test_the_storyteller_rank_caps_levels() -> void:
	state.add_souls(10_000, NOW)
	assert_eq(state.level_up("ember_fox", leveling, 30, NOW), PackedStringArray())
	var errors := state.level_up("ember_fox", leveling, 30, NOW)  # rank 3: max level 13
	assert_eq(errors.size(), 1)
	assert_string_contains(errors[0], "cap 13")
	assert_eq(state.get_monster("ember_fox")["level"], 13)
	state.add_storyteller_xp(300, leveling, NOW)  # rank 4: max level 14
	assert_eq(state.level_up("ember_fox", leveling, 30, NOW), PackedStringArray())
	assert_eq(state.get_monster("ember_fox")["level"], 14)


func test_no_monster_goes_past_level_60_whatever_the_cap() -> void:
	var data := state.to_dict()
	data["monsters"]["ember_fox"]["level"] = 59
	data["storyteller"]["rank"] = 80
	data["currencies"]["gold"] = 1_000_000
	state = PlayerState.from_dict(data)
	state.add_souls(1_000_000, NOW)
	assert_eq(state.level_up("ember_fox", leveling, 99, NOW), PackedStringArray())
	assert_eq(state.get_monster("ember_fox")["level"], 60)
	assert_gt(state.level_up("ember_fox", leveling, 99, NOW).size(), 0)
	assert_eq(state.get_monster("ember_fox")["level"], 60)
	_assert_still_valid()


func test_level_up_of_an_unknown_monster_is_an_error() -> void:
	assert_eq(state.level_up("nope", leveling, 30, NOW).size(), 1)


# --- Storyteller Rank ----------------------------------------------------------------

func test_storyteller_xp_raises_the_rank_and_carries_over() -> void:
	# Rank 3 with 140 XP; 3 -> 4 needs 266 (200 × 1.1^3), 4 -> 5 needs 293.
	watch_signals(state)
	assert_eq(state.add_storyteller_xp(500, leveling, NOW), 2)
	assert_eq(state.get_storyteller_rank(), 5)
	assert_eq(state.get_storyteller_xp(), 640 - 266 - 293)
	assert_signal_emitted(state, "changed")
	_assert_still_valid()


func test_storyteller_xp_needs_a_positive_amount() -> void:
	assert_eq(state.add_storyteller_xp(0, leveling, NOW), 0)
	assert_eq([state.get_storyteller_rank(), state.get_storyteller_xp()], [3, 140])


# --- wins ----------------------------------------------------------------------------

func test_a_win_gives_souls_and_the_same_amount_as_storyteller_xp() -> void:
	watch_signals(state)
	var gains := 150
	assert_eq(state.grant_win_souls(gains, leveling, NOW), PackedStringArray())
	assert_eq(state.get_currency("souls"), 490)
	# 140 + 150 = 290: one rank (266), 24 left.
	assert_eq([state.get_storyteller_rank(), state.get_storyteller_xp()], [4, 24])
	assert_signal_emit_count(state, "changed", 1)
	_assert_still_valid()


func test_a_monster_at_the_cap_still_counts_for_the_storyteller() -> void:
	state.add_souls(10_000, NOW)
	state.level_up("ember_fox", leveling, 30, NOW)  # now at the rank cap, 13
	state.grant_win_souls(200, leveling, NOW)
	assert_eq(state.get_storyteller_rank(), 4)


func test_an_invalid_win_changes_nothing() -> void:
	watch_signals(state)
	assert_eq(state.grant_win_souls(0, leveling, NOW).size(), 1)
	assert_eq(state.grant_win_souls(-5, leveling, NOW).size(), 1)
	assert_eq(state.get_currency("souls"), 340)
	assert_eq(state.get_storyteller_xp(), 140)
	assert_signal_not_emitted(state, "changed")


## A state of rank `rank` that beat the first `titans` region Titans.
func _titan_state(titans: int, rank := 100) -> PlayerState:
	var data := state.to_dict()
	data["storyteller"]["rank"] = rank
	for i in titans:
		data["campaign"]["stars"][leveling.titans[i]] = 1
	return PlayerState.from_dict(data)


func test_each_region_titan_beaten_raises_the_cap() -> void:
	assert_eq(leveling.titans.size(), 4)
	for expected: Array in [[0, 30], [1, 35], [2, 40], [3, 45], [4, 50]]:
		assert_eq(leveling.cap_for(_titan_state(expected[0]), 0), expected[1],
				"%d titans" % expected[0])
	for beaten: Array in [[5, 55], [6, 60], [7, 60]]:
		assert_eq(leveling.titan_cap(beaten[0]), beaten[1])


func test_the_higher_of_the_server_and_the_titans_wins() -> void:
	assert_eq(leveling.cap_for(_titan_state(1), 44), 44, "server above")
	assert_eq(leveling.cap_for(_titan_state(3), 32), 45, "server below")
	assert_eq(leveling.cap_for(_titan_state(2), 0), 40, "unknown server")
	assert_eq(leveling.max_level(leveling.cap_for(_titan_state(4, 5), 0), 5), 15, "rank lower")
	assert_eq(leveling.cap_for(_titan_state(4), leveling.cap_for(_titan_state(4), 0)), 50)


func test_the_next_titan_that_raises_the_cap() -> void:
	assert_eq(leveling.raising_titan(_titan_state(0), 0), leveling.titans[0])
	assert_eq(leveling.raising_titan(_titan_state(2), 0), leveling.titans[2])
	assert_eq(leveling.raising_titan(_titan_state(0), 40), "", "35 would not pass 40")
	assert_eq(leveling.raising_titan(_titan_state(4), 0), "", "none left")


func test_a_titan_beaten_lets_a_level_be_bought() -> void:
	var data := _titan_state(1).to_dict()
	data["monsters"]["ember_fox"]["level"] = 30
	data["currencies"]["souls"] = 100000000
	data["currencies"]["gold"] = 100000000
	var rich := PlayerState.from_dict(data)
	assert_eq(rich.level_up("ember_fox", leveling, 30, NOW), PackedStringArray())
	assert_eq(rich.get_monster("ember_fox")["level"], 31)
