extends GutTest
## E10-23: every main screen stays inside the safe area, on phones and tablets.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const PROFILE_PATH := "user://test_sizes_profile.json"
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]
## Screen sizes in pixels: 16:9, 19.5:9, 20:9, a large phone and two tablets.
const SCREENS: Array[Vector2i] = [Vector2i(360, 640), Vector2i(360, 780), Vector2i(360, 800),
		Vector2i(412, 915), Vector2i(768, 1024), Vector2i(800, 1280)]
const DESIGN := Vector2(360, 640)
## A notch and a gesture bar, in interface pixels, on the tall phones only.
const NOTCH := 32.0
const GESTURE := 24.0

var _motion_path := ""


func before_all() -> void:
	_motion_path = Motion.path
	Motion.path = "user://test_sizes_motion.cfg"
	Motion.set_reduced(true)


func after_all() -> void:
	DirAccess.remove_absolute(PROFILE_PATH)
	DirAccess.remove_absolute(Motion.path)
	Motion.path = _motion_path
	Motion.load_setting()


## The interface size the stretch settings give a screen (canvas_items, expand).
func _logical(screen: Vector2i) -> Vector2:
	var scale := minf(screen.x / DESIGN.x, screen.y / DESIGN.y)
	return (Vector2(screen) / scale).floor()


func _player() -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 40
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 30, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	for id in Campaign.load_from(DataLoader.new()).level_ids():
		data["campaign"]["stars"][id] = 1
	return PlayerState.from_dict(data)


func _open(size: Vector2, notch: float, gesture: float) -> Control:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(size)
	add_child_autofree(viewport)
	var main: Control = load(MAIN).instantiate()
	main.player = _player()
	main.clock = func() -> int: return NOW + 7200
	main.quit_app = func() -> void: pass
	main.profile = PlayerProfile.new(PseudoRules.load_from(DataLoader.new()), PROFILE_PATH)
	main.safe_area.mobile = false
	main.safe_area.source = func() -> Dictionary:
		return {"safe": Rect2(0, notch, size.x, size.y - notch - gesture), "window": size}
	viewport.add_child(main)
	await wait_process_frames(3)
	return main


## The visible controls reaching out of `main`. What scrolls or is clipped may.
func _outside(main: Control) -> Array[String]:
	var bounds := main.get_global_rect().grow(1.0)
	var found: Array[String] = []
	var queue: Array[Node] = [main]
	while not queue.is_empty():
		var node: Node = queue.pop_back()
		var control := node as Control
		if control:
			if not control.is_visible_in_tree() or control is CombatPopups:
				continue
			var rect := control.get_global_rect()
			if rect.has_area() and not bounds.encloses(rect):
				found.append("%s %s" % [main.get_path_to(control), rect])
				continue
			if control is ScrollContainer or control.clip_contents:
				continue
		queue.append_array(node.get_children())
	return found


func _check(main: Control, screen: String) -> void:
	await wait_process_frames(3)
	assert_eq(_outside(main), [] as Array[String], screen)


func test_every_screen_stays_in_the_safe_area() -> void:
	for screen in SCREENS:
		var size := _logical(screen)
		var tall := size.y >= size.x * SafeArea.TALL
		var notch := NOTCH if tall else 0.0
		var gesture := GESTURE if tall else 0.0
		var main := await _open(size, notch, gesture)
		var label := "%s " % screen
		assert_eq(main.position.y, notch, label)
		assert_eq(main.size.y, size.y - notch - gesture, label)
		assert_eq(main.size.x, minf(size.x, SafeArea.MAX_WIDTH), label)
		assert_almost_eq(main.position.x, (size.x - main.size.x) / 2.0, 1.0, label)
		main.get_expedition_popup().show()
		await _check(main, label + "expeditions")
		main.get_expedition_popup().hide()
		await _check(main, label + "home")
		main.get_home().get_settings_button().pressed.emit()
		await _check(main, label + "settings")
		main.get_home().close_settings()
		main.get_name_popup().open(main.profile)
		await _check(main, label + "name")
		main.get_name_popup().close()
		for tab: String in NavBar.TABS + (["well", BossScreen.ECHO, BossScreen.TITAN] as Array[String]):
			main.show_tab(tab)
			await _check(main, label + tab)
		main.show_tab("grimoire")
		main._show_sheet_from_team(TEAM[0])
		await _check(main, label + "sheet")
		main.show_tab("grimoire")
		main.get_grimoire().open_upgrade(TEAM[0])
		await _check(main, label + "upgrades")
		main.show_home()
		main.show_dailies()
		await _check(main, label + "quests")
		main.show_home()
		main.show_leaderboard("well", "home")
		await _check(main, label + "leaderboard")
		main.show_home()
		main.show_profile()
		await _check(main, label + "profile")
		main.show_home()
		main.show_book()
		await _check(main, label + "book")
		main.show_home()
		main.show_campaign()
		await _check(main, label + "campaign")
		main.show_level_placement("dunes_01")
		main.get_dialogue().skip()
		await _check(main, label + "placement")
		# The tallest case: with the notice of exhausted monsters.
		var roster: Array[Dictionary] = []
		for id: String in TEAM:
			roster.append({"monster_id": id, "level": 30})
		var placed: Array = main.player.get_team()
		main.get_placement().setup(roster, {}, PackedStringArray([TEAM[0]]))
		await _check(main, label + "placement with a notice")
		main.get_placement().setup(roster)
		for i in placed.size():
			main.get_placement().board.place(i, placed[i]["row"], placed[i]["col"])
		main.get_placement().deselect()
		main.get_placement().get_confirm_button().pressed.emit()
		await _check(main, label + "fight")
		main.get_fight().get_replay().skip_to_result()
		await _check(main, label + "result")
		main.get_parent().queue_free()
		await wait_process_frames(2)
