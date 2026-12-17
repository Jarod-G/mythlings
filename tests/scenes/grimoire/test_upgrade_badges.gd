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
	data["monsters"]["granite_ram"] = {"level": 1, "stars": 1,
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


func test_the_bang_follows_the_chain_down_to_the_awaken_button() -> void:
	_grimoire.get_cell("ember_fox").pressed.emit()
	await wait_process_frames(3)
	var sheet := _grimoire.get_sheet()
	assert_true(_grimoire.has_upgrade_badge("ember_fox"), "the card")
	assert_true(sheet.has_stats_badge(), "the tab that holds the buttons")
	var upgrade := _grimoire.get_upgrade_screen()
	assert_true(upgrade.has_action_badge("awaken"), "the button itself")
	assert_false(upgrade.has_action_badge("level"), "no level to pay: no mark on it")
	upgrade.get_awaken_button().long_pressed.emit()
	await wait_process_frames(3)
	assert_false(upgrade.has_action_badge("awaken"), "paid: the mark goes at once")
	assert_false(sheet.has_stats_badge(), "and the tab's")
	_grimoire.close_sheet()
	assert_false(_grimoire.has_upgrade_badge("ember_fox"))


func test_a_monster_to_upgrade_with_nothing_to_pay_shows_no_mark_anywhere() -> void:
	_grimoire.get_cell("tide_sprite").pressed.emit()
	await wait_process_frames(3)
	assert_false(_grimoire.get_sheet().has_stats_badge())


## E10-62: a new monster keeps its "!" on its card, and the tab's, until its sheet was opened once.
func test_a_new_monster_is_marked_until_its_sheet_is_opened() -> void:
	var other := ""
	for id in _state.get_monster_ids():
		if id != "ember_fox":
			other = id
	assert_ne(other, "")
	assert_false(_grimoire.has_upgrade_badge(other), "owned from the start: seen")
	# As if it had just been captured: it is not in the seen list.
	var seen: PackedStringArray = _main._seen_monsters
	seen.remove_at(seen.find(other))
	_main._seen_monsters = seen
	_main.show_home()
	_main.get_nav_bar().get_tab_button("grimoire").pressed.emit()
	await wait_process_frames(3)
	assert_true(_grimoire.has_upgrade_badge(other), "its card")
	_grimoire.get_cell(other).pressed.emit()
	await wait_process_frames(3)
	_grimoire.close_sheet()
	assert_false(_grimoire.has_upgrade_badge(other), "opened once: the mark is gone")


func test_looking_at_a_monster_not_owned_marks_nothing_seen() -> void:
	# Its sheet ("where to capture it") is opened, then it is captured: it is still new.
	_grimoire.get_cell("tide_sprite").pressed.emit()
	await wait_process_frames(3)
	_grimoire.close_sheet()
	assert_false(_main._seen_monsters.has("tide_sprite"), "not owned: not marked seen")


## #652: the × goes through the same path as the back gesture.
func test_closing_with_the_cross_clears_the_new_mark() -> void:
	assert_true(_state.awaken(MonsterCatalog.load_from(DataLoader.new()).get_def("ember_fox"),
			_upgrades, NOW).is_empty())
	var seen: PackedStringArray = _main._seen_monsters
	seen.remove_at(seen.find("granite_ram"))
	_main._seen_monsters = seen
	_grimoire.show_state(_state)
	_main._refresh_badges()
	assert_true(_grimoire.has_upgrade_badge("granite_ram"))
	assert_true(_main.get_nav_bar().has_badge("grimoire"))
	_grimoire.get_cell("granite_ram").pressed.emit()
	await wait_process_frames(2)
	watch_signals(_grimoire)
	_grimoire.get_sheet().get_close_button().pressed.emit()
	assert_false(_grimoire.is_sheet_open())
	assert_signal_emit_count(_grimoire, "sheet_closed", 1)
	assert_false(_grimoire.has_upgrade_badge("granite_ram"))
	assert_false(_main.get_nav_bar().has_badge("grimoire"))
