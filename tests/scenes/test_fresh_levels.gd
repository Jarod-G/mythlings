extends GutTest
## No screen keeps an old level (#903).

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]
var _main: Control
var _state: PlayerState

func _start(level := 1) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": level, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	data["monsters"]["kodama_sprout"] = {"level": 1, "stars": 0, "relics": [null, null], "talents": [null, null, null], "obtained_at": NOW}
	data["currencies"]["souls"] = 900000
	data["currencies"]["gold"] = 900000
	data["campaign"]["stars"]["dunes_01"] = 1
	_state = PlayerState.from_dict(data)
	assert_not_null(_state)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)

func _up(id: String, n := 5) -> void:
	_main.show_tab("grimoire")
	var g: GrimoireScreen = _main._grimoire
	g.open_sheet(id)
	g.open_upgrade(id)
	for i in n:
		g.get_upgrade_screen().level_up()
	assert_eq(_state.get_monster(id)["level"], 1 + n, "state " + id)

func _levels() -> Dictionary:
	var out := {}
	for unit in _main._placement.board.roster:
		out[unit["monster_id"]] = unit.get("level")
	return out

func test_a_grid_after_close() -> void:
	await _start()
	_up("kodama_sprout")
	_main._grimoire.close_sheet()
	assert_eq(_main._grimoire.get_cell("kodama_sprout").get_level_text(), tr("ui.team.level") % 6, "GRID CARD")
	_main.show_tab("home"); _main.show_tab("grimoire")
	assert_eq(_main._grimoire.get_cell("kodama_sprout").get_level_text(), tr("ui.team.level") % 6, "grid after tab change")

func test_e_capture_while_board_kept() -> void:
	await _start()
	_main.show_campaign(); _main.show_level_placement("dunes_02"); _main.get_dialogue().skip()
	_main.get_placement().confirm()
	var d: Dictionary = _state.to_dict()["monsters"]["ember_fox"].duplicate(true)
	_state._data["monsters"]["scarab_ward"] = d
	assert_true(_state.owns("scarab_ward"))
	_main._edit_team()
	assert_true(_levels().has("scarab_ward"), "NEW CAPTURE IN PICKER")


func test_b_grid_stars_and_sort_after_close() -> void:
	await _start()
	_main.show_tab("grimoire")
	var g: GrimoireScreen = _main._grimoire
	g.set_sort("level")
	_up("storm_hare")
	g.close_sheet()
	assert_eq(g.get_cell_ids()[0], "storm_hare", "sorted again")
	g.open_sheet("kodama_sprout")
	_state._data["monsters"]["kodama_sprout"]["stars"] = 2
	g.close_sheet()
	assert_eq(g.get_cell("kodama_sprout")._stars_label.text, "2")


func test_f_the_kept_board_shows_new_levels_in_the_same_cells() -> void:
	await _start()
	_main.show_campaign()
	_main.show_level_placement("dunes_02")
	_main.get_dialogue().skip()
	var before: Array = _main.get_placement().board.to_team()
	_main.get_placement().confirm()
	_state._data["monsters"]["ember_fox"]["level"] = 9
	_main._edit_team()
	assert_eq(_levels()["ember_fox"], 9)
	for unit: Dictionary in _main.get_placement().board.to_team():
		for old: Dictionary in before:
			if old["monster_id"] == unit["monster_id"]:
				assert_eq([unit["row"], unit["col"]], [old["row"], old["col"]], unit["monster_id"])


func test_g_a_saved_team_with_old_levels_shows_and_fights_with_the_current_ones() -> void:
	await _start()
	_main.show_campaign()
	_main.show_level_placement("dunes_02")
	_main.get_dialogue().skip()
	_main.get_placement().confirm()
	_state._data["monsters"]["ember_fox"]["level"] = 9
	_main.show_tab("home")
	_main.show_team_editor()
	assert_eq(_levels()["ember_fox"], 9, "team editor")
	_main.show_campaign()
	_main.show_level_placement("dunes_03")
	_main.get_dialogue().skip()
	assert_eq(_levels()["ember_fox"], 9, "next fight")
