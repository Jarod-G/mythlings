extends GutTest
## E10-71: the monster of the sheet stands on the islet of its element and jumps when tapped.

const ELEMENTS: Array[String] = ["flame", "tide", "sylve", "rock", "storm", "frost"]

var _stage: ElementIslet


func before_each() -> void:
	Motion.path = "user://test_sheet_header.cfg"
	_stage = ElementIslet.new()
	add_child_autofree(_stage)
	_stage.element_id = "flame"
	_stage.get_portrait().show_monster("ember_fox", "flame", true)


func after_each() -> void:
	Motion.set_reduced(false, get_tree())
	Motion.path = Motion.DEFAULT_PATH
	Motion.load_setting()


func _tap(from: Vector2, to: Vector2) -> void:
	for entry: Array in [[true, from], [false, to]]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = entry[0]
		event.position = entry[1]
		_stage._gui_input(event)


func test_each_element_has_its_islet() -> void:
	for element in ELEMENTS:
		assert_true(ResourceLoader.exists(ElementIslet.ISLET % element), element)


func test_a_tap_jumps_once() -> void:
	watch_signals(_stage)
	_tap(Vector2(70, 60), Vector2(70, 60))
	_tap(Vector2(70, 60), Vector2(70, 60))
	assert_signal_emit_count(_stage, "jumped", 1)


func test_a_swipe_is_not_a_tap() -> void:
	watch_signals(_stage)
	_tap(Vector2(100, 60), Vector2(20, 60))
	assert_signal_not_emitted(_stage, "jumped")


func test_a_silhouette_stays_still() -> void:
	_stage.get_portrait().show_monster("ember_fox", "flame", false)
	assert_false(_stage.jump())


func test_reduced_motion_is_static() -> void:
	Motion.set_reduced(true, get_tree())
	_stage.jump()
	await wait_seconds(0.3)
	assert_eq(_stage.get_float_offset(), 0.0)
	for picture: Control in _stage.get_portrait().get_children():
		assert_eq(picture.offset_transform_position, Vector2.ZERO)
		assert_eq(picture.offset_transform_scale, Vector2.ONE)


func test_the_feet_are_on_the_ground() -> void:
	_stage.show_monster("ember_fox", "flame", true)
	var portrait := _stage.get_portrait()
	assert_almost_eq(portrait.position.y + portrait.get_feet_height(), ElementIslet.FEET, 1.0)
