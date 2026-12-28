extends GutTest
## #965: nothing of Home covers something else, on a short, a tall and a wide screen.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM: Array[String] = ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp",
		"storm_hare"]
## What shows of a monster, over its feet.
const BODY := Rect2(-30, -64, 60, 64)
## The fire of the picture, in its screen pixels.
const FIRE := Rect2(160, 392, 40, 40)


func after_each() -> void:
	CampArt.clock = CampArt.system_hour


func _open(screen: Vector2) -> Control:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": int(i / 3.0), "col": i % 3})
	data["campaign"]["stars"]["dunes_20"] = 3
	var main: Control = load(MAIN).instantiate()
	main.player = PlayerState.from_dict(data)
	assert_not_null(main.player)
	main.clock = func() -> int: return NOW
	main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = screen
	add_child_autofree(frame)
	frame.add_child(main)
	await wait_process_frames(4)
	return main


func test_nothing_overlaps_at_the_three_sizes() -> void:
	for screen: Vector2 in [Vector2(360, 640), Vector2(360, 770), Vector2(412, 732)]:
		var main: Control = await _open(screen)
		var home: HomeScreen = main.get_home()
		home.show_goal({"kind": "test"}, "Titre", "Ligne")
		home.show_visitor({"id": "fafnir_wyrm", "region": "granite_forges"}, "rock")
		await wait_process_frames(2)
		var rects := {"play": main.get_play_button().get_global_rect(),
				"goal": home.get_goal_plate().get_global_rect(),
				"visitor": home.get_visitor().get_global_rect()}
		var plates := [home.get_quests_button(), home.get_book_button(), home.get_team_button(),
				home.get_letter_button(), home.get_chest()]
		for i in plates.size():
			rects["plate %d" % i] = plates[i].get_global_rect()
		var house := home.get_house_spot().get_global_rect()
		rects["house"] = house
		var backdrop := home.get_backdrop()
		var at := backdrop.global_position
		var feet := backdrop.get_team_feet()
		assert_eq(feet.size(), 5)
		for i in feet.size():
			rects["monster %d" % i] = Rect2(at + feet[i] + BODY.position, BODY.size)
		var names := rects.keys()
		for i in names.size():
			assert_true(home.get_global_rect().encloses(rects[names[i]]),
					"%s out at %s" % [names[i], screen])
			for j in range(i + 1, names.size()):
				assert_false(rects[names[i]].intersects(rects[names[j]]),
						"%s over %s at %s" % [names[i], names[j], screen])
		var fire := Rect2(at + backdrop.picture_offset() + FIRE.position, FIRE.size)
		for i in feet.size():
			assert_false(fire.intersects(rects["monster %d" % i]), "over the fire at %s" % screen)
		main.get_parent().queue_free()
		await wait_process_frames(2)
