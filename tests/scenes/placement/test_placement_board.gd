extends GutTest
## E2-2: placement state (who is on which cell, undo) and the C1 team it hands to the core.

const ENEMY_INPUT_PATH := "res://tests/fixtures/combat/c1_example_input.json"


func _roster() -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	for id in ["ember_fox", "granite_ram", "lantern_wisp", "tide_sprite", "storm_hare"]:
		roster.append({"monster_id": id, "level": 3})
	return roster


func _fill(board: PlacementBoard) -> void:
	var cells := [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 0), Vector2i(1, 2)]
	for i in cells.size():
		board.place(i, cells[i].x, cells[i].y)


func test_starts_on_the_bench() -> void:
	var board := PlacementBoard.new(_roster())
	assert_eq(board.placed_count(), 0)
	assert_eq(board.cell_of(0), PlacementBoard.BENCH)
	assert_false(board.can_undo())
	assert_false(board.is_complete())


func test_place_puts_the_monster_on_the_cell() -> void:
	var board := PlacementBoard.new(_roster())
	assert_true(board.place(2, 1, 1))
	assert_eq(board.monster_at(1, 1), 2)
	assert_eq(board.cell_of(2), Vector2i(1, 1))
	assert_eq(board.monster_at(0, 0), -1)


func test_place_outside_the_grid_is_refused() -> void:
	var board := PlacementBoard.new(_roster())
	assert_false(board.place(0, 2, 0))
	assert_false(board.place(0, 0, 3))
	assert_false(board.place(9, 0, 0))
	assert_false(board.can_undo())


func test_moving_onto_a_taken_cell_swaps() -> void:
	var board := PlacementBoard.new(_roster())
	board.place(0, 0, 0)
	board.place(1, 1, 2)
	assert_true(board.place(0, 1, 2))
	assert_eq(board.monster_at(1, 2), 0)
	assert_eq(board.monster_at(0, 0), 1)


func test_bench_monster_onto_a_taken_cell_sends_the_other_to_the_bench() -> void:
	var board := PlacementBoard.new(_roster())
	board.place(0, 0, 0)
	board.place(1, 0, 0)
	assert_eq(board.monster_at(0, 0), 1)
	assert_false(board.is_placed(0))


func test_full_grid_keeps_one_empty_cell() -> void:
	var roster := _roster()
	roster.append({"monster_id": "hollow_moth", "level": 1})
	var board := PlacementBoard.new(roster)
	_fill(board)
	assert_true(board.is_complete())
	assert_false(board.place(5, 1, 1), "a 6th monster cannot fill the empty cell")
	assert_true(board.place(5, 0, 0), "but it can take a placed monster's cell")
	assert_eq(board.placed_count(), 5)


func test_undo_reverts_the_last_move_only() -> void:
	var board := PlacementBoard.new(_roster())
	board.place(0, 0, 0)
	board.place(1, 0, 1)
	board.place(0, 0, 1)
	assert_true(board.undo())
	assert_eq(board.monster_at(0, 0), 0)
	assert_eq(board.monster_at(0, 1), 1)
	assert_true(board.undo())
	assert_false(board.is_placed(1))
	assert_true(board.undo())
	assert_false(board.undo())


func test_remove_and_undo() -> void:
	var board := PlacementBoard.new(_roster())
	board.place(3, 1, 0)
	assert_true(board.remove(3))
	assert_false(board.remove(3))
	board.undo()
	assert_eq(board.cell_of(3), Vector2i(1, 0))


func test_to_team_is_a_valid_c1_player_team() -> void:
	var board := PlacementBoard.new(_roster())
	_fill(board)
	var team := board.to_team()
	assert_eq(team.size(), 5)
	assert_eq(team[4], {"monster_id": "storm_hare", "level": 3, "row": 1, "col": 2})
	var input: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ENEMY_INPUT_PATH))
	input["teams"]["player"] = team
	assert_eq(CombatLogValidator.new().validate_input(input), PackedStringArray())


func test_to_team_keeps_extra_unit_keys() -> void:
	var roster := _roster()
	roster[0]["orders"] = {"target": "weakest"}
	var board := PlacementBoard.new(roster)
	board.place(0, 1, 1)
	assert_eq(board.to_team()[0]["orders"], {"target": "weakest"})
