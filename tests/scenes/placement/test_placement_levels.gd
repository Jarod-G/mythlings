extends GutTest
## Bug #611: the saved team shows its real levels in placement (C3 units carry none).

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]


func test_team_monsters_show_their_level_in_cells_and_sheet() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": 30, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	var main: Control = load(MAIN).instantiate()
	main.player = PlayerState.from_dict(data)
	main.clock = func() -> int: return NOW
	main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(main)
	await wait_process_frames(2)
	main.show_campaign()
	main.show_level_placement("dunes_01")
	main.get_dialogue().skip()
	var placement: PlacementScreen = main.get_placement()
	var cell := placement.get_cell(0, 0)
	assert_eq(cell.get_level_text(), "Niv. 30")
	placement.tap(cell)
	placement.remove_selected()
	placement.open_picker(0, 0)
	var sheet: Array = placement.get_picker_rows().filter(func(row: Button) -> bool:
			return (row.find_child("Level", true, false) as Label).text == "Niv. 30")
	assert_eq(sheet.size(), 1, "the removed monster is offered with its level")
