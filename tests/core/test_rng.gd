extends GutTest


func _sequence(rng: Rng, count: int) -> Array:
	var values := []
	for i in count:
		values.append(rng.int_range(0, 1_000_000))
		values.append(rng.next_float())
	return values


func test_same_seed_gives_same_sequence() -> void:
	var a := Rng.new(42)
	var b := Rng.new(42)
	assert_eq(_sequence(a, 100), _sequence(b, 100))


func test_different_seeds_give_different_sequences() -> void:
	assert_ne(_sequence(Rng.new(1), 20), _sequence(Rng.new(2), 20))


func test_get_seed_returns_initial_seed() -> void:
	assert_eq(Rng.new(1234).get_seed(), 1234)


func test_state_can_be_restored() -> void:
	var rng := Rng.new(7)
	rng.int_range(0, 100)
	var saved := rng.get_state()
	var expected := _sequence(rng, 10)
	rng.set_state(saved)
	assert_eq(_sequence(rng, 10), expected)


func test_int_range_stays_within_bounds() -> void:
	var rng := Rng.new(99)
	var seen := {}
	for i in 1000:
		seen[rng.int_range(3, 6)] = true
	var values := seen.keys()
	values.sort()
	assert_eq(values, [3, 4, 5, 6])


func test_chance_extremes() -> void:
	var rng := Rng.new(5)
	for i in 100:
		assert_false(rng.chance(0.0))
		assert_true(rng.chance(1.0))


func test_pick_on_empty_array_returns_null() -> void:
	assert_null(Rng.new(1).pick([]))


func test_pick_weighted_index_ignores_zero_weights() -> void:
	var rng := Rng.new(3)
	for i in 200:
		assert_eq(rng.pick_weighted_index([0, 5, 0]), 1)


func test_pick_weighted_index_with_no_weight_returns_minus_one() -> void:
	assert_eq(Rng.new(3).pick_weighted_index([0, 0]), -1)


func test_shuffle_is_deterministic_and_keeps_elements() -> void:
	var a := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
	var b := a.duplicate()
	Rng.new(2024).shuffle(a)
	Rng.new(2024).shuffle(b)
	assert_eq(a, b)
	var sorted := a.duplicate()
	sorted.sort()
	assert_eq(sorted, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
