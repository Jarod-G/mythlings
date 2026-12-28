extends GutTest
## E10-13, #857: the camp behind Home, its menu objects and the AFK chest.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM: Array[String] = ["ember_fox", "tide_sprite"]

var _main: Control


## A team of two and one monster on the bench, last collected at NOW, opened two hours later.
func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for id: String in TEAM + ["granite_ram"]:
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	for i in TEAM.size():
		data["team"].append({"monster_id": TEAM[i], "row": 0, "col": i})
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW + 7200
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func _backdrop() -> HomeBackdrop:
	return _main.get_home().get_backdrop()


func test_the_team_is_in_the_scene() -> void:
	assert_eq(_backdrop().get_team(), PackedStringArray(TEAM))


func test_the_chest_shows_the_core_gains_and_opens_the_collect_panel() -> void:
	_main.get_expedition_popup().hide()
	var chest: AfkChest = _main.get_home().get_chest()
	var gains := Expeditions.load_from(DataLoader.new()).pending(_main.player,
			MonsterCatalog.load_from(DataLoader.new()), NOW + 7200)
	assert_gt(gains["gold"], 0)
	assert_eq(chest.get_amount_text(), NumberFormat.compact(gains["gold"]))
	assert_true(chest.is_claimable())
	chest.pressed.emit()
	assert_true(_main.get_expedition_popup().visible)
	_main.collect_expeditions()
	assert_eq(chest.get_amount_text(), "")
	assert_false(chest.is_claimable())


func test_the_chest_is_apart_from_the_play_button_and_on_screen() -> void:
	var chest: Rect2 = _main.get_home().get_chest().get_global_rect()
	assert_false(chest.grow(7.9).intersects(_main.get_play_button().get_global_rect()))
	assert_true(Rect2(_main.global_position, Vector2(360, 640)).encloses(chest))
	assert_lte(chest.end.y, _main.get_home().get_global_rect().end.y)


func test_play_names_the_next_level_only() -> void:
	_main.get_home().show_next_level("forest_lanterns", 20, 0, 60)
	await wait_process_frames(2)
	assert_eq(_main.get_home().get_play_detail(),
			tr("ui.home.play_detail") % [tr("region.forest_lanterns.name"), 20])


## The plates go by pairs on the sides, "Coffre" beside "Jouer".
func test_the_plates_go_by_pairs() -> void:
	var home: HomeScreen = _main.get_home()
	var screen := home.get_global_rect()
	var quests := home.get_quests_button().get_global_rect()
	var book := home.get_book_button().get_global_rect()
	var team := home.get_team_button().get_global_rect()
	var letter := home.get_letter_button().get_global_rect()
	for plate: Rect2 in [quests, book, team, letter, home.get_chest().get_global_rect()]:
		assert_eq(plate.size, HomeScreen.PLATE)
		assert_true(screen.encloses(plate))
	for pair: Array in [[quests, team], [book, letter]]:
		assert_eq(pair[0].position.y, pair[1].position.y)
		assert_eq(pair[0].position.x - screen.position.x, screen.end.x - pair[1].end.x)
	var chest := home.get_chest().get_global_rect()
	var play: Rect2 = _main.get_play_button().get_global_rect()
	assert_lt(chest.end.x, play.position.x)
	assert_eq(chest.end.y, play.end.y)


func test_the_board_and_the_book_of_the_picture_open_their_screens() -> void:
	var home: HomeScreen = _main.get_home()
	watch_signals(home)
	home.get_book_spot().pressed.emit()
	assert_signal_emitted(home, "book_requested")


func test_no_badge_leaves_its_plate() -> void:
	var home: HomeScreen = _main.get_home()
	for entry: CampEntry in [home.get_quests_button(), home.get_letter_button(), home.get_chest()]:
		for badge in entry.find_children("*", "Badge", true, false):
			badge.show()
			assert_true(entry.get_global_rect().encloses(badge.get_global_rect()), entry.get_caption())


func test_the_house_is_the_one_of_the_rank() -> void:
	var home: HomeScreen = _main.get_home()
	assert_eq(_backdrop().get_house(), 0)
	assert_eq(home.get_growth_text(), "", "nothing new at the first stage")
	home.show_storyteller(32, 0, 100, {})
	assert_eq(_backdrop().get_house(), 6)
	assert_eq(home.get_growth_text(), tr("ui.camp.new.house_07"), "only the last of several")
	assert_true(_backdrop().is_growing())
	_backdrop().step(HomeBackdrop.FADE_SECONDS + 0.1)
	assert_false(_backdrop().is_growing())
	home.hide()
	home.show()
	assert_false(_backdrop().is_growing(), "once")


func test_a_tall_phone_puts_more_sky_over_the_picture() -> void:
	assert_eq(HomeBackdrop.offset_for(640.0), Vector2(0, 46))
	var tall := HomeBackdrop.offset_for(HomeBackdrop.BASE_HEIGHT + 160.0)
	assert_eq(tall, Vector2(0, 96))
	assert_eq(HomeBackdrop.offset_for(HomeBackdrop.BASE_HEIGHT - 1.0).y, -42.0,
			"a short screen cuts the sky first")
	assert_eq(HomeBackdrop.offset_for(714.0, 412.0).x, 26.0, "a wide one centres the picture")


func test_the_scene_pauses_off_screen_and_in_the_background() -> void:
	var fps_on_home := Engine.max_fps
	assert_true(_backdrop().is_running())
	assert_eq(fps_on_home, HomeBackdrop.MAX_FPS)
	_main.show_tab("storyteller")
	assert_false(_backdrop().is_running())
	assert_ne(Engine.max_fps, HomeBackdrop.MAX_FPS)
	_main.show_home()
	assert_true(_backdrop().is_running())
	_backdrop().notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_false(_backdrop().is_running())
	_backdrop().notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_true(_backdrop().is_running())


func test_the_gold_pops_from_the_chest_and_bounces_it() -> void:
	var home: HomeScreen = _main.get_home()
	_main.get_expedition_popup().hide()
	var chest := home.get_chest()
	var mouth := _backdrop().get_global_transform() * _backdrop().chest_point
	assert_true(chest.get_global_rect().has_point(mouth), "aimed at the chest, not a corner")
	watch_signals(_backdrop())
	for i in 90:
		_backdrop().step(1.0 / 30.0)
	assert_signal_emitted(_backdrop(), "coin_landed")
	assert_true(chest.is_bouncing())


func test_reduce_motion_freezes_a_still_picture() -> void:
	_backdrop().set_reduce_motion(true)
	var still := _backdrop().snapshot()
	await wait_process_frames(5)
	assert_false(_backdrop().is_running())
	assert_eq(_backdrop().snapshot(), still)


func test_the_loop_is_deterministic_and_the_team_hops() -> void:
	var runs := []
	for run in 2:
		var scene := HomeBackdrop.new()
		scene.size = Vector2(360, 554)
		add_child_autofree(scene)
		scene.set_team(PackedStringArray(TEAM))
		scene.set_process(false)
		var hopped := false
		for i in 300:
			scene.step(1.0 / 30.0)
			hopped = hopped or scene.is_hopping(0)
		assert_true(hopped)
		runs.append(scene.snapshot())
	assert_eq(runs[0], runs[1])
