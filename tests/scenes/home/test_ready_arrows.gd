extends GutTest
## #907: arrows over the team monsters of Home that can level up.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control
var _state: PlayerState


## Home with a team of `levels`, owning `souls` and `gold`.
func _open(levels := [1, 1, 1, 1, 1], souls := 100000, gold := 100000) -> HomeReadyArrows:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": levels[i], "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	data["currencies"]["souls"] = souls
	data["currencies"]["gold"] = gold
	_state = PlayerState.from_dict(data)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.get_dialogue().skip()
	_main.show_home()
	var arrows: HomeReadyArrows = _main.get_home().get_ready_arrows()
	arrows.held = func() -> bool: return false
	await wait_process_frames(3)
	return arrows


func test_the_core_lists_the_lowest_first() -> void:
	await _open([5, 2, 9, 2, 7])
	var insight := TeamInsight.load_from(DataLoader.new())
	assert_eq(insight.ready_to_level(_state, TEAM), [1, 3, 0, 4, 2] as Array[int])


func test_nothing_to_pay_shows_no_arrow() -> void:
	var arrows := await _open([1, 1, 1, 1, 1], 0, 0)
	assert_eq(arrows.get_shown().size(), 0)


func test_at_most_two_arrows_clear_of_the_tags() -> void:
	var arrows := await _open()
	var shown := arrows.get_shown()
	assert_between(shown.size(), 1, 2)
	var home: HomeScreen = _main.get_home()
	for i in shown.size():
		var rect := arrows.get_arrow(i).get_global_rect()
		assert_eq(rect.size, HomeReadyArrows.TOUCH)
		for control: Control in [home.get_play_button(), home.get_team_button().get_tag(),
				home.get_quests_button().get_tag(), home.get_book_button().get_tag()]:
			assert_false(rect.intersects(control.get_global_rect()))
		assert_true(home.get_backdrop().is_eager(shown[i]))


func test_a_tap_opens_the_team_level_sheet_and_the_arrows_follow() -> void:
	var arrows := await _open()
	arrows.get_arrow(0).pressed.emit()
	var sheet: TeamLevelSheet = _main.get_home_team_level()
	assert_true(sheet.visible)
	sheet.choose(TeamLeveling.MAX)
	sheet.confirm()
	_state.spend_currency("souls", _state.get_currency("souls"), NOW)
	_main._refresh_badges()
	await wait_process_frames(2)
	assert_eq(arrows.get_shown().size(), 0)


func test_no_arrow_while_the_tutorial_points_or_while_petting() -> void:
	var arrows := await _open()
	arrows.held = func() -> bool: return true
	await wait_process_frames(2)
	assert_eq(arrows.get_shown().size(), 0)
	arrows.held = func() -> bool: return false
	_main.get_home().get_petting().pet(0)
	await wait_process_frames(2)
	assert_eq(arrows.get_shown().size(), 0)


func test_no_arrow_over_a_trophy() -> void:
	var arrows := await _open()
	var home: HomeScreen = _main.get_home()
	home.show_trophies(CampTrophies.PLACES.keys())
	await wait_process_frames(2)
	var trophies := home.get_trophies()
	for i in arrows.get_shown().size():
		for region in trophies.get_regions():
			var rect := trophies.rect_of(region)
			rect.position += trophies.global_position
			assert_false(arrows.get_arrow(i).get_global_rect().intersects(rect), region)
