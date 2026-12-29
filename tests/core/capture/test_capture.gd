extends GutTest
## E4-3: capture by drop (GDD §6). One roll per win and per monster, a Thread of Fate that
## guarantees the capture, duplicates turned into fragments, legendaries on Guardians only.

const NOW := 1796083200
const MONSTER := "ember_fox"

var loader: DataLoader
var rules: CaptureRules
var state: PlayerState


func before_each() -> void:
	loader = DataLoader.new()
	rules = CaptureRules.load_from(loader)
	state = PlayerState.new_game(NOW)


func _monster(rarity: String, id := MONSTER) -> MonsterDef:
	return MonsterDef.new({"id": id, "element": "flame", "rarity": rarity, "lineage": "drac",
			"role": "blade", "hp": 100, "atk": 10, "def": 10, "spd": 10,
			"passive_id": "", "ultimate_id": ""})


## Rules where a roll never (0) or always (1) succeeds.
func _fixed_rules(chance: float, guaranteed_at := 1000, fragments := 7) -> CaptureRules:
	var table := {}
	for rarity in MonsterDef.RARITIES:
		table[rarity] = {"id": rarity, "chance": chance, "guaranteed_at": guaranteed_at,
				"duplicate_fragments": fragments}
	return CaptureRules.new(loader, table)


func _assert_still_valid() -> void:
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


# --- data --------------------------------------------------------------------------

func test_the_rates_and_guarantees_are_the_gdd_values() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var expected := {"common": [0.10, 30], "rare": [0.04, 75], "epic": [0.015, 200], "legendary": [0.005, 600]}
	for rarity: String in expected:
		assert_almost_eq(rules.chance(rarity), float(expected[rarity][0]), 0.000001, rarity)
		assert_eq(rules.guaranteed_at(rarity), expected[rarity][1], rarity)
		assert_gt(rules.duplicate_fragments(rarity), 0, rarity)


func test_missing_and_invalid_rows_are_errors() -> void:
	CaptureRules.new(loader, {"common": {"id": "common", "chance": 1.5, "guaranteed_at": 0, "duplicate_fragments": 0}})
	assert_eq(loader.errors.size(), 4, "%s" % [loader.errors])


# --- Thread of Fate ------------------------------------------------------------------

func test_every_rarity_is_captured_exactly_at_its_threshold() -> void:
	var never := CaptureRules.load_from(loader)
	for rarity in MonsterDef.RARITIES:
		never.set_chance(rarity, 0.0)
		var monster := _monster(rarity, rarity + "_monster")
		var threshold := never.guaranteed_at(rarity)
		var rng := Rng.new(1)
		for fight in range(1, threshold):
			var result := state.roll_capture(monster, never, true, rng, NOW)
			if result["captured"]:
				fail_test("%s captured at fight %d" % [rarity, fight])
				return
		assert_false(state.owns(monster.id), rarity)
		assert_eq(state.get_thread_of_fate(monster.id), threshold - 1, rarity)
		var last := state.roll_capture(monster, never, true, rng, NOW)
		assert_eq([last["captured"], last["guaranteed"], last["new"]], [true, true, true], rarity)
		assert_true(state.owns(monster.id), rarity)
		assert_eq(state.get_thread_of_fate(monster.id), 0, rarity)
	_assert_still_valid()


func test_a_lucky_capture_resets_the_thread() -> void:
	var monster := _monster("common")
	for i in 3:
		state.roll_capture(monster, _fixed_rules(0.0), false, Rng.new(1), NOW)
	assert_eq(state.get_thread_of_fate(MONSTER), 3)
	var result := state.roll_capture(monster, _fixed_rules(1.0), false, Rng.new(1), NOW)
	assert_eq([result["captured"], result["guaranteed"], result["thread"]], [true, false, 0])
	assert_eq(state.get_thread_of_fate(MONSTER), 0)


func test_each_monster_has_its_own_thread() -> void:
	state.roll_capture(_monster("common"), _fixed_rules(0.0), false, Rng.new(1), NOW)
	assert_eq(state.get_thread_of_fate(MONSTER), 1)
	assert_eq(state.get_thread_of_fate("tide_sprite"), 0)


# --- result ------------------------------------------------------------------------

func test_a_new_monster_starts_at_level_1() -> void:
	watch_signals(state)
	state.roll_capture(_monster("common"), _fixed_rules(1.0), false, Rng.new(1), NOW + 60)
	assert_eq(state.get_monster(MONSTER), {"level": 1, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW + 60,
			"rare_colours": false, "rare_shown": false,
			"awakened_shown": true})
	assert_eq(state.get_fragments(MONSTER), 0)
	assert_eq(state.get_updated_at(), NOW + 60)
	assert_signal_emit_count(state, "changed", 1)
	_assert_still_valid()


func test_a_duplicate_gives_fragments_and_keeps_the_monster() -> void:
	var monster := _monster("rare")
	var always := _fixed_rules(1.0, 1000, 7)
	state.roll_capture(monster, always, false, Rng.new(1), NOW)
	var result := state.roll_capture(monster, always, false, Rng.new(1), NOW + 60)
	assert_eq([result["captured"], result["new"], result["fragments"]], [true, false, 7])
	state.roll_capture(monster, always, false, Rng.new(1), NOW + 90)
	assert_eq(state.get_fragments(MONSTER), 14)
	assert_eq(state.get_monster(MONSTER)["obtained_at"], NOW)
	_assert_still_valid()


func test_a_missed_roll_only_moves_the_thread() -> void:
	var result := state.roll_capture(_monster("common"), _fixed_rules(0.0), false, Rng.new(1), NOW)
	assert_eq(result, {"monster_id": MONSTER, "captured": false, "guaranteed": false, "new": false,
			"fragments": 0, "thread": 1, "rare_unlocked": false})
	assert_false(state.owns(MONSTER))
	_assert_still_valid()


# --- legendaries -------------------------------------------------------------------

func test_legendaries_only_drop_on_guardians() -> void:
	watch_signals(state)
	var legendary := _monster("legendary")
	assert_eq(state.roll_capture(legendary, _fixed_rules(1.0), false, Rng.new(1), NOW), {})
	assert_false(state.owns(MONSTER))
	assert_eq(state.get_thread_of_fate(MONSTER), 0, "no thread outside Guardians")
	assert_signal_emit_count(state, "changed", 0)
	assert_true(state.roll_capture(legendary, _fixed_rules(1.0), true, Rng.new(1), NOW)["captured"])


func test_an_enemy_cannot_be_captured() -> void:
	assert_eq(state.roll_capture(_monster(""), _fixed_rules(1.0), true, Rng.new(1), NOW), {})
	assert_eq(state.get_thread_of_fate(MONSTER), 0)


# --- randomness --------------------------------------------------------------------

func test_the_drop_rate_follows_the_data() -> void:
	var rng := Rng.new(2026)
	var captures := 0
	var rate := _fixed_rules(0.25, 1000000)
	for i in 4000:
		if state.roll_capture(_monster("common"), rate, false, rng, NOW)["captured"]:
			captures += 1
	assert_between(captures, 900, 1100)


func test_the_same_seed_gives_the_same_captures() -> void:
	assert_eq(_sequence(5), _sequence(5))


func _sequence(seed: int) -> Array:
	var fresh := PlayerState.new_game(NOW)
	var rng := Rng.new(seed)
	var results := []
	for i in 50:
		results.append(fresh.roll_capture(_monster("common"), rules, false, rng, NOW)["captured"])
	return results


# --- rare colours --------------------------------------------------------------------

func _rare_rules(rare_chance: float, chance := 1.0) -> CaptureRules:
	var rare := _fixed_rules(chance)
	for rarity in MonsterDef.RARITIES:
		rare.set_rare_chance(rarity, rare_chance)
	return rare


func test_every_rarity_has_the_rare_colours_chance_of_the_csv() -> void:
	for rarity in MonsterDef.RARITIES:
		assert_almost_eq(rules.rare_chance(rarity), 0.01, 0.000001, rarity)


func test_a_capture_unlocks_the_rare_colours_and_shows_them() -> void:
	var result := state.roll_capture(_monster("common"), _rare_rules(1.0), false, Rng.new(1), NOW)
	assert_true(result["rare_unlocked"])
	assert_true(state.get_monster(MONSTER)["rare_colours"])
	assert_true(state.get_monster(MONSTER)["rare_shown"])
	_assert_still_valid()


func test_a_duplicate_rolls_too_and_still_gives_its_fragments() -> void:
	state.roll_capture(_monster("common"), _rare_rules(0.0), false, Rng.new(1), NOW)
	var result := state.roll_capture(_monster("common"), _rare_rules(1.0), false, Rng.new(1), NOW)
	assert_true(result["rare_unlocked"])
	assert_eq(result["fragments"], 7)


func test_colours_already_unlocked_are_not_rolled_again() -> void:
	var rare := _rare_rules(1.0)
	state.roll_capture(_monster("common"), rare, false, Rng.new(1), NOW)
	state.set_rare_shown(MONSTER, false, NOW)
	var result := state.roll_capture(_monster("common"), rare, false, Rng.new(1), NOW)
	assert_false(result["rare_unlocked"])
	assert_false(state.get_monster(MONSTER)["rare_shown"])


func test_an_escaped_monster_gets_no_rare_colours() -> void:
	var result := state.roll_capture(_monster("common"), _rare_rules(1.0, 0.0), false, Rng.new(1), NOW)
	assert_false(result["rare_unlocked"])


func test_the_rare_roll_leaves_the_capture_rolls_unchanged() -> void:
	var drawn: Array[int] = []
	for rare_chance: float in [0.0, 1.0]:
		var rng := Rng.new(5)
		PlayerState.new_game(NOW).roll_capture(_monster("common"), _rare_rules(rare_chance, 0.5),
				false, rng, NOW)
		drawn.append(rng.int_range(0, 1000000))
	assert_eq(drawn[0], drawn[1])


func test_the_shown_look_needs_unlocked_colours() -> void:
	assert_false(state.set_rare_shown(MONSTER, true, NOW), "not owned")
	state.roll_capture(_monster("common"), _rare_rules(0.0), false, Rng.new(1), NOW)
	assert_false(state.set_rare_shown(MONSTER, true, NOW), "not unlocked")
	assert_false(state.get_monster(MONSTER)["rare_shown"])
	state.roll_capture(_monster("common"), _rare_rules(1.0), false, Rng.new(2), NOW)
	assert_true(state.set_rare_shown(MONSTER, false, NOW))
	assert_true(state.set_rare_shown(MONSTER, true, NOW))
	assert_true(state.get_monster(MONSTER)["rare_shown"])
	_assert_still_valid()
