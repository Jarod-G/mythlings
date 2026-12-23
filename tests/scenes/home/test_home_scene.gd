extends GutTest
## E10-13: the idle battle behind Home and the AFK chest.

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


## #496: the longest region name and a two-digit level still leave the chest alone.
func test_a_long_region_name_does_not_push_the_play_button_under_the_chest() -> void:
	_main.get_home().show_next_level("forest_lanterns", 20, 0, 60)
	await wait_process_frames(2)
	var button: Button = _main.get_play_button()
	var chest: Rect2 = _main.get_home().get_chest().get_global_rect()
	assert_false(chest.grow(7.9).intersects(button.get_global_rect()))
	assert_string_contains(_main.get_home().get_play_detail(), "Niv. 20")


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


func test_the_coins_fly_into_the_chest_and_bounce_it() -> void:
	var home: HomeScreen = _main.get_home()
	var chest := home.get_chest()
	var mouth := _backdrop().get_global_transform() * _backdrop().chest_point
	assert_true(chest.get_global_rect().has_point(mouth), "aimed at the chest, not a corner")
	watch_signals(_backdrop())
	for i in 300:
		_backdrop().step(1.0 / 30.0)
	assert_signal_emitted(_backdrop(), "coin_landed")
	assert_true(chest.is_bouncing())


func test_reduce_motion_freezes_a_still_picture() -> void:
	_backdrop().set_reduce_motion(true)
	var still := _backdrop().snapshot()
	await wait_process_frames(5)
	assert_false(_backdrop().is_running())
	assert_eq(_backdrop().snapshot(), still)
	assert_false(still["wild"].is_empty())


func test_the_loop_is_deterministic_and_drops_coins() -> void:
	var runs := []
	for run in 2:
		var scene := HomeBackdrop.new()
		scene.size = Vector2(360, 568)
		add_child_autofree(scene)
		scene.set_process(false)
		scene.set_team(PackedStringArray(TEAM))
		scene.set_process(false)
		var dropped := false
		for i in 300:
			scene.step(1.0 / 30.0)
			dropped = dropped or scene.snapshot()["drops"] > 0
		assert_true(dropped)
		runs.append(scene.snapshot())
	assert_eq(runs[0], runs[1])


func test_the_team_stands_on_the_path() -> void:
	var scene := _backdrop()
	var feet := scene.get_team_feet()
	assert_eq(feet.size(), TEAM.size())
	for foot in feet:
		assert_lt(absf(foot.y - HomeScenery.path_y(scene.size, foot.x)), HomeScenery.PATH_HALF)


func test_the_path_runs_between_the_top_bar_and_the_play_button() -> void:
	var scene := _backdrop()
	var origin := scene.global_position.y
	var play: float = _main.get_play_button().get_global_rect().position.y
	for x in range(0, int(scene.size.x) + 1, 20):
		var middle := origin + HomeScenery.path_y(scene.size, x)
		assert_gt(middle - HomeScenery.PATH_HALF, _main.global_position.y + 640.0 * 0.4)
		assert_lt(middle + HomeScenery.PATH_HALF, play)


## E15-5: Home takes the colours of the Granite Forges once the player is there.
func test_the_forges_have_their_own_home_ground() -> void:
	var backdrop := HomeBackdrop.new()
	add_child_autofree(backdrop)
	backdrop.set_place("granite_forges")
	assert_eq(backdrop.get_place(), "granite_forges")
	var colors: Dictionary = HomeScenery.PLACES["granite_forges"]
	for name: String in colors:
		assert_true(name.begins_with("CANOPY") or (HomeScenery as Script)
				.get_script_constant_map().has(name), "%s is a forest colour" % name)


func test_every_wild_monster_has_its_strip() -> void:
	for kind: String in HomeBackdrop.WILD_KINDS:
		var texture: Texture2D = load(HomeBackdrop.wild_strip(kind))
		assert_eq(texture.get_width() % texture.get_height(), 0, kind)
