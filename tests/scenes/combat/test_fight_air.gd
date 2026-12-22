extends GutTest
## #751: what moves in the air of each fight ground.


func _backdrop(place: String) -> FightBackdrop:
	var backdrop := FightBackdrop.new()
	backdrop.size = Vector2(360, 640)
	add_child_autofree(backdrop)
	backdrop.set_place(place)
	return backdrop


func test_each_region_has_its_own_air_in_small_numbers() -> void:
	for pair: Array in [["amber_dunes", ["streak"]], ["deep_archipelago", ["bubble"]],
			["forest_lanterns", ["glow", "speck"]], ["granite_forges", ["speck"]]]:
		var particles := _backdrop(pair[0]).particles()
		assert_between(particles.size(), 1, FightBackdrop.MAX_PARTICLES, pair[0])
		var kinds := {}
		for particle in particles:
			kinds[particle["kind"]] = true
			assert_lte((particle["color"] as Color).a, 0.45, "soft: %s" % pair[0])
		assert_eq(kinds.keys(), pair[1], pair[0])


func test_the_boss_grounds_keep_to_their_mist() -> void:
	for place in ["titan", "echo"]:
		assert_eq(_backdrop(place).particles().size(), 0, place)


func test_it_moves_and_stands_still_with_reduced_motion() -> void:
	var backdrop := _backdrop("granite_forges")
	var before: Vector2 = backdrop.particles()[0]["at"]
	await wait_process_frames(5)
	assert_ne(backdrop.particles()[0]["at"], before)
	backdrop.set_reduce_motion(true)
	before = backdrop.particles()[0]["at"]
	await wait_process_frames(5)
	assert_eq(backdrop.particles()[0]["at"], before)


func test_the_same_air_every_time() -> void:
	assert_eq(_backdrop("deep_archipelago").particles(), _backdrop("deep_archipelago").particles())
