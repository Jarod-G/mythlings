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


func test_christmas_dresses_the_scene_and_comes_off() -> void:
	_home.set_season("christmas")
	var nodes: Array[Node] = _home.get_winter().nodes()
	assert_eq(nodes.size(), 4)
	assert_true(nodes.all(func(node: Node) -> bool: return node.is_inside_tree()))
	_home.set_season("")
	await wait_process_frames(2)
	assert_true(nodes.all(func(node: Variant) -> bool: return not is_instance_valid(node)))


func test_no_hat_on_the_monsters() -> void:
	_home.set_season("christmas")
	for body in _home.get_backdrop().get_bodies():
		assert_eq(body.get_child(0).get_child_count(), 0)


func test_no_trim_lies_along_the_top_edge() -> void:
	_home.set_season("christmas")
	for child in _home.get_children():
		assert_false(child is WinterTrim, "no trim on the screen itself")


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
		for place: Rect2 in HomeScreen.PLACES.values():
			var drawn := Rect2(place.position + HomeBackdrop.offset_for(ground.size.y), place.size)
			assert_false(patch.intersects(drawn), str(patch))
