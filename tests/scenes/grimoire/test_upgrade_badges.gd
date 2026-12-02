extends GutTest
## E10-34: the "upgrade available" mark of the team screen on Grimoire cards and on the tab.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _grimoire: GrimoireScreen
var _state: PlayerState
var _upgrades: Upgrades
var _cost: Dictionary


func before_each() -> void:
	_upgrades = Upgrades.load_from(DataLoader.new())
	_cost = _upgrades.awakening_cost(2)
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 40
	data["monsters"]["ember_fox"] = {"level": 11, "stars": 1,
			"relics": [null, null], "talents": [null, null, null], "obtained_at": NOW}
	data["fragments"] = {"ember_fox": int(_cost["fragments"])}
	data["currencies"]["essences"]["flame"] = int(_cost["essences"])
	_state = PlayerState.from_dict(data)
	assert_not_null(_state)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.quit_app = func() -> void: pass
	_main.clock = func() -> int: return NOW
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.get_nav_bar().get_tab_button("grimoire").pressed.emit()
	_grimoire = _main.get_grimoire()
	await wait_process_frames(3)


func test_an_upgradable_monster_is_marked_and_the_tab_has_a_dot() -> void:
	assert_true(_grimoire.has_upgrade_badge("ember_fox"))
	assert_false(_grimoire.has_upgrade_badge("tide_sprite"), "not owned")
	_main.show_home()
	assert_true(_main.get_nav_bar().has_badge("grimoire"))


func test_the_marks_clear_once_nothing_can_be_upgraded() -> void:
	assert_true(_state.awaken(MonsterCatalog.load_from(DataLoader.new()).get_def("ember_fox"),
			_upgrades, NOW).is_empty())
	_grimoire.get_cell("ember_fox").pressed.emit()
	await wait_process_frames(2)
	_grimoire.close_sheet()
	assert_false(_grimoire.has_upgrade_badge("ember_fox"))
	assert_false(_main.get_nav_bar().has_badge("grimoire"))


func test_the_card_follows_the_rule_of_the_team_screen() -> void:
	_main.show_home()
	_main.get_nav_bar().get_tab_button("team").pressed.emit()
	assert_true(_main.get_team_screen().has_upgrade_badge("ember_fox"))
