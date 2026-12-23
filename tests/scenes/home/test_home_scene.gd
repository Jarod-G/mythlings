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
	assert_eq(_main.get_home().get_play_detail(), "Niveau 20")


## The tags go by pairs: same size and margin, 44 high.
func test_the_tags_go_by_pairs() -> void:
	var home: HomeScreen = _main.get_home()
	var screen := home.get_global_rect()
	var quests := home.get_quests_button().get_tag().get_global_rect()
	var book := home.get_book_button().get_tag().get_global_rect()
	var chest := home.get_chest().get_tag().get_global_rect()
	var letter := home.get_letter_button().get_tag().get_global_rect()
	for tag: Rect2 in [quests, book, chest, letter, home.get_team_button().get_tag().get_global_rect()]:
		assert_eq(tag.size.y, CampEntry.TAG_HEIGHT)
		assert_eq(tag.size.x, quests.size.x)
	for pair: Array in [[quests, book], [chest, letter]]:
		assert_eq(pair[0].position.y, pair[1].position.y)
		assert_eq(pair[0].position.x - screen.position.x, screen.end.x - pair[1].end.x)
	for place: String in HomeScreen.PLACES:
		assert_true(HomeScreen.PLACES[place][0].merge(HomeScreen.PLACES[place][1]).size.y >= 48.0,
				place)


func test_each_object_and_its_tag_are_one_touch_area() -> void:
	var home: HomeScreen = _main.get_home()
	for entry: CampEntry in [home.get_quests_button(), home.get_book_button(),
			home.get_team_button(), home.get_chest(), home.get_letter_button()]:
		var area := entry.get_global_rect()
		assert_true(area.encloses(entry.get_tag().get_global_rect()), entry.get_caption())
		assert_true(area.encloses(Rect2(entry.get_global_transform() * entry.object_rect().position,
				entry.object_rect().size)), entry.get_caption())
		assert_true(home.get_global_rect().encloses(area), entry.get_caption())


## Alone or five, the team stays clear of the tags and of "Jouer".
func test_the_team_is_never_under_a_tag() -> void:
	var home: HomeScreen = _main.get_home()
	var scene := _backdrop()
	var tags: Array[Rect2] = [_main.get_play_button().get_global_rect()]
	for entry: CampEntry in [home.get_quests_button(), home.get_book_button(),
			home.get_team_button(), home.get_chest(), home.get_letter_button()]:
		tags.append(entry.get_tag().get_global_rect())
	var five := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]
	for count in [1, 2, 3, 4, 5]:
		scene.set_team(PackedStringArray(five.slice(0, count)))
		for foot in scene.get_team_feet():
			var body := Rect2(scene.global_position + foot + Vector2(-20, -40), Vector2(40, 40))
			for tag in tags:
				assert_false(tag.intersects(body), "team of %d at %s" % [count, foot])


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
	assert_eq(HomeBackdrop.offset_for(HomeBackdrop.BASE_HEIGHT), Vector2.ZERO)
	var tall := HomeBackdrop.offset_for(HomeBackdrop.BASE_HEIGHT + 160.0)
	assert_eq(tall, Vector2(0, 96))
	var frame: Control = _main.get_parent()
	frame.size = Vector2(360, 800)
	_main.size = frame.size
	await wait_process_frames(3)
	var home: HomeScreen = _main.get_home()
	assert_eq(_main.get_play_button().position, HomeScreen.PLAY_RECT.position + tall)
	assert_eq(home.get_chest().position.y, HomeScreen.PLACES["chest"][0].position.y + tall.y)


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
