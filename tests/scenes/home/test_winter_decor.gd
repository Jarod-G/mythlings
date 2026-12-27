extends GutTest
## E10-70: the Christmas dressing of Home, only during its season.

const HOME := preload("res://scenes/home/home_screen.tscn")

var _home: HomeScreen


func before_each() -> void:
	_home = HOME.instantiate()
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_home)
	_home.show_team(PackedStringArray(["ember_fox", "tide_sprite"]))


func after_each() -> void:
	Motion.load_setting()


func test_nothing_is_created_outside_the_season() -> void:
	_home.set_season("")
	assert_null(_home.get_winter())
	assert_eq(_home.find_children("*", "WinterSnow", true, false), [])


func test_christmas_dresses_the_scene_and_the_team_and_comes_off() -> void:
	_home.set_season("christmas")
	var winter := _home.get_winter()
	assert_eq(winter.hats().size(), 2)
	var nodes: Array[Node] = winter.nodes() + winter.hats()
	assert_true(nodes.all(func(node: Node) -> bool: return node.is_inside_tree()))
	_home.set_season("")
	await wait_process_frames(2)
	assert_true(nodes.all(func(node: Variant) -> bool: return not is_instance_valid(node)))


func test_no_trim_lies_along_the_top_edge() -> void:
	_home.set_season("christmas")
	assert_eq(_home.get_winter().nodes().size(), 4)
	for child in _home.get_children():
		assert_false(child is WinterTrim, "no trim on the screen itself")


func test_a_new_team_gets_its_hats() -> void:
	_home.set_season("christmas")
	_home.show_team(PackedStringArray(["ember_fox", "tide_sprite", "granite_ram"]))
	assert_eq(_home.get_winter().hats().size(), 3)


func test_the_snowman_waves_unless_motion_is_reduced() -> void:
	_home.set_season("christmas")
	var ground := _home.get_winter().ground()
	ground.set_still(false)
	ground.wave()
	assert_true(ground.is_waving())
	ground.set_still(true)
	ground.wave()
	assert_false(ground.is_waving())


func test_the_snow_stays_off_the_objects_and_the_tags() -> void:
	var ground := WinterGround.new()
	ground.size = Vector2(360, HomeBackdrop.BASE_HEIGHT)
	autofree(ground)
	var patches := ground.snow_patches()
	assert_gt(patches.size(), 10)
	for patch in patches:
		for place: Array in HomeScreen.PLACES.values():
			assert_false(patch.intersects(place[0]) or patch.intersects(place[1]), str(patch))
