extends GutTest
## Saved teams on the placement screen (#748).

const SCREEN := preload("res://scenes/placement/placement_screen.tscn")
const IDS := ["ember_fox", "granite_ram", "moss_toad", "tide_sprite", "storm_hare", "sun_cobra"]

var _screen: PlacementScreen
var _changes: Array = []


func before_each() -> void:
	_changes = []
	_screen = SCREEN.instantiate()
	add_child_autofree(_screen)
	var roster: Array[Dictionary] = []
	for i in 5:
		@warning_ignore("integer_division")
		roster.append({"monster_id": IDS[i], "level": 1, "row": i / 3, "col": i % 3})
	var others: Array[Dictionary] = [{"monster_id": IDS[5], "level": 1}]
	_screen.setup(roster, {}, PackedStringArray(), others, {"ember_fox": 100, "granite_ram": 20})
	_screen.saved_team_changed.connect(func(slot: int, team_name: String, units: Array) -> void:
		_changes.append([slot, team_name, units]))


func _unit(id: String, row: int, col: int) -> Dictionary:
	return {"monster_id": id, "row": row, "col": col}


func _open(slots: Array) -> SavedTeamsSheet:
	_screen.set_saved_teams(slots)
	_screen.get_saved_teams_button().pressed.emit()
	return _screen.get_saved_teams_sheet()


func _option(sheet: SavedTeamsSheet, slot: int, action: String) -> void:
	sheet.get_more_button(slot).pressed.emit()
	sheet.get_option(action).pressed.emit()


func test_save_in_a_free_slot_stores_the_grid() -> void:
	var sheet := _open([null, null, null])
	sheet.get_card(0).pressed.emit()
	assert_eq(_changes.size(), 1)
	assert_eq(_changes[0][1], "Équipe 1")
	assert_eq(_changes[0][2].size(), 5)
	assert_eq(_changes[0][2][0].keys(), ["monster_id", "row", "col"])


func test_replacing_and_freeing_ask_first() -> void:
	var sheet := _open([{"name": "Boss", "units": [_unit("ember_fox", 0, 0)]}, null, null])
	_option(sheet, 0, "save")
	assert_eq(_changes, [])
	sheet.get_popup().get_button(1).pressed.emit()
	assert_eq(_changes, [], "cancelled")
	_option(sheet, 0, "save")
	sheet.get_popup().get_button(0).pressed.emit()
	assert_eq(_changes[0][1], "Boss", "keeps its name")
	_option(sheet, 0, "empty")
	sheet.get_popup().get_button(0).pressed.emit()
	assert_eq(_changes[1], [0, "", []])


func test_rename_keeps_the_units() -> void:
	var sheet := _open([{"name": "1", "units": [_unit("ember_fox", 0, 0)]}, null, null])
	assert_eq(sheet.name_of(0), "Équipe 1", "a cloud copy only kept the slot number")
	_option(sheet, 0, "rename")
	sheet.get_name_entry().text = "  Titan "
	sheet.get_popup().get_button(0).pressed.emit()
	assert_eq(_changes, [[0, "Titan", [_unit("ember_fox", 0, 0)]]])


func test_load_places_cells_and_orders_only_on_screen() -> void:
	var saved := _unit("sun_cobra", 1, 2)
	saved["orders"] = {"target": PlayerState.TARGET_ORDERS[1]}
	var sheet := _open([{"name": "A", "units": [saved, _unit("ember_fox", 0, 1)]}, null, null])
	sheet.get_card(0).pressed.emit()
	assert_false(sheet.visible)
	assert_eq(_screen.board.placed_count(), 2)
	assert_eq(_screen.board.monster_at(1, 2), 5)
	assert_eq(_screen.board.monster_at(0, 1), 0)
	assert_eq(_screen.board.order_of(5, "target"), PlayerState.TARGET_ORDERS[1])
	assert_eq(_screen.get_team_card_text(), "A")
	assert_eq(_changes, [], "nothing saved")


func test_the_team_on_the_grid_is_named_and_marked() -> void:
	_screen.set_saved_teams([null, null, null])
	assert_eq(_screen.get_team_card_text(), "Équipe libre")
	var units := _screen.board.to_saved_units()
	_screen.set_saved_teams([null, {"name": "Titan", "units": units}, null])
	assert_eq(_screen.get_team_card_text(), "Titan")
	_screen.open_saved_teams()
	assert_true(_screen.get_saved_teams_sheet().is_in_place(1))


func test_back_closes_the_options_then_the_sheet() -> void:
	var sheet := _open([{"name": "A", "units": [_unit("ember_fox", 0, 0)]}, null, null])
	sheet.get_more_button(0).pressed.emit()
	assert_true(_screen.close_saved_teams())
	assert_null(sheet.get_option("save"))
	assert_true(sheet.visible)
	assert_true(_screen.close_saved_teams())
	assert_false(sheet.visible)
	assert_false(_screen.close_saved_teams())


func test_a_blocked_monster_stays_out_with_its_name() -> void:
	_screen.setup([], {}, PackedStringArray(["ember_fox"]),
			[{"monster_id": "ember_fox", "level": 1}, {"monster_id": "moss_toad", "level": 1}])
	_screen.load_saved_team([_unit("ember_fox", 0, 0), _unit("moss_toad", 0, 1)])
	assert_eq(_screen.board.placed_count(), 1)
	assert_string_contains(_screen.get_notice(), "Renard de Braise")


func test_no_button_for_an_imposed_team() -> void:
	_screen.set_saved_teams([null, null, null], false)
	assert_false(_screen.get_saved_teams_button().visible)


func test_the_cloud_copy_has_no_team_name() -> void:
	var data := {"saved_teams": [null, {"name": "Secret", "units": []}, null]}
	assert_eq(CloudSave.without_team_names(data)["saved_teams"][1]["name"], "2")
	assert_eq(data["saved_teams"][1]["name"], "Secret", "the phone keeps it")
