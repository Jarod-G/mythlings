extends GutTest
## #252: the placement screen has a way out, back to where it was opened from.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var _main: Control
var _state: PlayerState


func before_each() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 10
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 30, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	for id in Campaign.load_from(DataLoader.new()).region_level_ids("amber_dunes"):
		data["campaign"]["stars"][id] = 1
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


## Leaves the placement shown with its button, and checks nothing was spent.
func _press_back(before: Dictionary) -> PlacementScreen:
	var placement: PlacementScreen = _main.get_placement()
	assert_true(placement.visible)
	assert_eq(placement.get_back_button().text, "Retour")
	placement.get_back_button().pressed.emit()
	assert_false(placement.visible)
	assert_null(_main.get_fight())
	assert_eq(_state.to_dict(), before)
	return placement


func test_back_from_a_campaign_level_opens_its_panel() -> void:
	var before := _state.to_dict()
	_main.play()
	_main.get_dialogue().skip()
	var map: CampaignScreen = _main.get_campaign()
	map.get_current_cell().pressed.emit()
	map.get_level_panel().get_fight_button().pressed.emit()
	_main.get_dialogue().skip()
	_press_back(before)
	assert_true(map.visible)
	assert_true(map.get_level_panel().visible)


func test_back_from_the_well_returns_to_it() -> void:
	_main.show_tab("well")
	var before := _state.to_dict()
	_main.get_well().get_fight_button().pressed.emit()
	_press_back(before)
	assert_true(_main.get_well().visible)


func test_back_from_the_echo_and_the_titan_returns_to_their_tab() -> void:
	for boss: String in ["echo", "titan"]:
		_main.show_tab(boss)
		var before := _state.to_dict()
		_main.get_boss().get_fight_button(boss).pressed.emit()
		_press_back(before)
		assert_true(_main.get_boss().visible, boss)
		assert_eq(_main.get_nav_bar().get_current(), "events")


func test_back_leaves_at_once_with_a_monster_selected() -> void:
	_main.show_tab("well")
	_main.get_well().get_fight_button().pressed.emit()
	var placement: PlacementScreen = _main.get_placement()
	placement.tap(placement.get_cell(0, 0))
	assert_eq(placement.get_selected(), 0)
	_press_back(_state.to_dict())


func test_the_button_is_on_screen_and_clear_of_the_orders() -> void:
	_main.show_tab("well")
	_main.get_well().get_fight_button().pressed.emit()
	var placement: PlacementScreen = _main.get_placement()
	placement.tap(placement.get_cell(0, 0))
	await wait_process_frames(2)
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	var back := placement.get_back_button().get_global_rect()
	assert_gte(back.size.y, 48.0)
	assert_true(screen.encloses(back))
	assert_false(back.intersects(placement.get_order_panel().get_global_rect()))
	assert_true(screen.encloses(placement.get_confirm_button().get_global_rect()))
