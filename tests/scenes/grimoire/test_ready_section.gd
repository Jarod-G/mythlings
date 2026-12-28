extends GutTest
## #917: the monsters that can level up now come first in the Grimoire.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _grimoire: GrimoireScreen
var _state: PlayerState


func _start(souls: int) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 40
	for id: String in ["ember_fox", "tide_sprite", "granite_ram"]:
		data["monsters"][id] = {"level": 2, "stars": 0,
				"relics": [null, null], "talents": [null, null, null], "obtained_at": NOW}
	data["currencies"]["souls"] = souls
	data["currencies"]["gold"] = 100000
	_state = PlayerState.from_dict(data)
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
	_grimoire.filter_by("", GrimoireScreen.TAB_ALL)
	await wait_process_frames(3)


func _card(id: String) -> MonsterCard:
	return _grimoire.get_cell(id) as MonsterCard


func _headers() -> Array:
	return [_grimoire._ready_header.visible, _grimoire._others_header.visible]


func test_nobody_ready_shows_no_section() -> void:
	await _start(0)
	assert_eq(_headers(), [false, false])
	assert_eq(_card("ember_fox").get_growth_text(), "")


func test_the_ready_ones_come_first_with_their_levels() -> void:
	await _start(100000)
	assert_eq(_headers(), [true, true])
	var first := _grimoire.get_cell_ids().slice(0, 3)
	first.sort()
	assert_eq(first, ["ember_fox", "granite_ram", "tide_sprite"])
	var insight := TeamInsight.load_from(DataLoader.new())
	assert_eq(_card("ember_fox").get_growth_text(),
			"+%d" % insight.levels_ready(_state, "ember_fox"))
	assert_false(_grimoire.has_upgrade_badge("ember_fox"), "the arrow replaces the \"!\"")


func test_filters_and_sort_apply_inside_each_section() -> void:
	await _start(100000)
	_grimoire.filter_by("flame", GrimoireScreen.TAB_ALL)
	assert_eq(_grimoire.get_shown_ids()[0], "ember_fox")
	assert_eq(_headers(), [true, true])
	_grimoire.filter_by("flame", GrimoireScreen.TAB_OWNED)
	assert_eq(_headers(), [true, false], "nothing else owned")
	_grimoire.set_sort("name")
	_grimoire.filter_by("", GrimoireScreen.TAB_ALL)
	var names := _grimoire.get_cell_ids().slice(0, 3).map(
			func(id: String) -> String: return tr("monster.%s.name" % id))
	var sorted := names.duplicate()
	sorted.sort()
	assert_eq(names, sorted)


func test_the_sections_move_only_once_the_sheet_closes() -> void:
	await _start(100000)
	var order := _grimoire.get_cell_ids()
	_grimoire.get_cell("ember_fox").pressed.emit()
	await wait_process_frames(2)
	_state._data["currencies"]["souls"] = 0
	assert_eq(_grimoire.get_cell_ids(), order)
	_grimoire.close_sheet()
	assert_eq(_headers(), [false, false])


func test_the_arrows_of_the_sheet_follow_the_grid() -> void:
	await _start(100000)
	var shown := _grimoire.get_shown_ids()
	_grimoire.open_sheet(shown[2])
	_grimoire.get_sheet().step_requested.emit(1)
	assert_eq(_grimoire.get_sheet().get_monster_id(), shown[3], "from the ready ones to the others")


## 36 monsters under 5 ms on the phone: here a wide margin for a slow CI machine.
func test_counting_the_levels_of_every_monster_is_quick() -> void:
	await _start(100000)
	var insight := TeamInsight.load_from(DataLoader.new())
	var ids := _grimoire.get_cell_ids()
	for id: String in ids:
		_state._data["monsters"][id] = _state.get_monster("ember_fox")
	var from := Time.get_ticks_usec()
	for id: String in ids:
		insight.levels_ready(_state, id)
	var spent := Time.get_ticks_usec() - from
	gut.p("levels of %d monsters: %d us" % [ids.size(), spent])
	assert_lt(spent, 20000)
