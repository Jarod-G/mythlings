extends GutTest
## #711: petting the monsters on Home.

const NOW := 1796083200

var _home: HomeScreen
var _petting: HomePetting
var _petted: Array[int] = []
var _max_fps := 0


func after_all() -> void:
	Engine.max_fps = _max_fps


func before_all() -> void:
	_max_fps = Engine.max_fps


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for id: String in ["ember_fox", "granite_ram"]:
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": id, "row": 0, "col": data["team"].size()})
	var main: Control = load("res://scenes/main.tscn").instantiate()
	main.player = PlayerState.from_dict(data)
	main.clock = func() -> int: return NOW
	main.quit_app = func() -> void: pass
	# Its own viewport: the GUT panel would take the taps.
	var view := SubViewport.new()
	view.size = Vector2i(360, 640)
	add_child_autofree(view)
	view.add_child(main)
	await wait_frames(3)
	_home = main.find_children("*", "HomeScreen", true, false)[0]
	_petting = _home.get_petting()
	_petted = []
	_petting.petted.connect(func(target: int) -> void: _petted.append(target))


func _tap(local: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = _petting.get_global_transform_with_canvas() * local
	event.global_position = event.position
	_petting.get_viewport().push_input(event, true)


func _middle(index: int) -> Vector2:
	return _home.get_backdrop().get_bodies()[index].position + HomePetting.MIDDLE


func test_a_tap_on_a_monster_reaches_it_through_the_screen() -> void:
	_tap(_middle(1))
	assert_true(_petting.is_waiting(1) or _petting.is_reacting(1))


func test_the_closest_answers_and_elsewhere_nothing_does() -> void:
	assert_eq(_petting.target_at(_middle(0) + Vector2(-3, 0)), 0)
	assert_eq(_petting.target_at(Vector2(350, 100)), HomePetting.NONE)


func test_repeated_taps_queue_one_reaction_only() -> void:
	_home.get_backdrop().set_reduce_motion(true)  # no lunge to wait for
	for i in 4:
		_petting.pet(0)
	assert_eq(_petted, [0] as Array[int])
	_petting.advance(HomePetting.SECONDS)
	_petting.advance(0.0)
	assert_eq(_petted, [0, 0] as Array[int])
	_petting.advance(HomePetting.SECONDS)
	_petting.advance(0.0)
	assert_false(_petting.is_reacting(0) or _petting.is_waiting(0))


func test_the_sprite_comes_back_to_its_place() -> void:
	_home.get_backdrop().set_reduce_motion(true)
	var sprite: Node2D = _home.get_backdrop().get_bodies()[0].get_child(0)
	var before := sprite.position
	_petting.pet(0)
	_petting.advance(HomePetting.SECONDS)
	assert_eq(sprite.position, before)


func test_the_loop_is_the_same_with_and_without_taps() -> void:
	var quiet := HomeBackdrop.new()
	var tapped := HomeBackdrop.new()
	var layer := HomePetting.new(tapped)
	for backdrop: HomeBackdrop in [quiet, tapped]:
		backdrop.size = Vector2(360, 500)
		add_child_autofree(backdrop)
		backdrop.set_team(PackedStringArray(["ember_fox"]))
		backdrop.set_process(false)
	add_child_autofree(layer)
	for i in 120:
		layer.pet(0)
		layer.advance(0.05)
		quiet.step(0.05)
		tapped.step(0.05)
	assert_eq(tapped.snapshot(), quiet.snapshot())
