extends GutTest
## E1-2: 2×3 grid, placement validation, targeting rules and area shapes.
## A cell is Vector2i(col, row): col 0..2 (left to right, facing columns), row 0 = front, 1 = back.

const NONE := Grid.NONE


func _cells(pairs: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for pair: Array in pairs:
		cells.append(Vector2i(pair[0], pair[1]))
	return cells


# --- placement -------------------------------------------------------------------

func test_a_full_player_team_is_valid() -> void:
	var team := _cells([[0, 0], [1, 0], [2, 0], [0, 1], [1, 1]])
	assert_eq(Grid.validate_player_team(team), PackedStringArray())


func test_player_team_needs_exactly_5() -> void:
	assert_eq(Grid.validate_player_team(_cells([[0, 0], [1, 0], [2, 0], [0, 1]])).size(), 1)
	assert_eq(Grid.validate_player_team(_cells([[0, 0], [1, 0], [2, 0], [0, 1], [1, 1], [2, 1]])).size(), 1)


func test_two_units_on_one_cell_are_rejected() -> void:
	var team := _cells([[0, 0], [0, 0], [2, 0], [0, 1], [1, 1]])
	assert_eq(Grid.validate_player_team(team).size(), 1)


func test_a_cell_outside_the_grid_is_rejected() -> void:
	var team := _cells([[0, 0], [1, 0], [3, 0], [0, 1], [1, 2]])
	assert_eq(Grid.validate_player_team(team).size(), 2)


func test_enemy_team_has_1_to_5_units() -> void:
	assert_eq(Grid.validate_enemy_team(_cells([[1, 0]])), PackedStringArray())
	assert_eq(Grid.validate_enemy_team(_cells([])).size(), 1)


# --- back-row protection -----------------------------------------------------------

func test_back_unit_is_protected_by_the_front_cell_of_its_column() -> void:
	var enemies := _cells([[0, 0], [0, 1], [1, 1]])
	assert_true(Grid.is_protected(Vector2i(0, 1), enemies))
	assert_false(Grid.is_protected(Vector2i(1, 1), enemies), "nobody in front of column 1")
	assert_false(Grid.is_protected(Vector2i(0, 0), enemies), "front row is never protected")


func test_reachable_skips_protected_units_except_for_stalkers() -> void:
	var enemies := _cells([[0, 0], [0, 1], [1, 1]])
	assert_eq(Grid.reachable(enemies, false), _cells([[0, 0], [1, 1]]))
	assert_eq(Grid.reachable(enemies, true), _cells([[0, 0], [0, 1], [1, 1]]))


# --- melee ---------------------------------------------------------------------------

func test_melee_hits_the_front_enemy_in_the_same_column() -> void:
	var enemies := _cells([[0, 0], [1, 0], [2, 0], [1, 1]])
	assert_eq(Grid.melee_target(Vector2i(2, 0), enemies, false), Vector2i(2, 0))


func test_melee_otherwise_hits_the_closest() -> void:
	# Column 2 is empty in front: closest reachable is the front enemy of column 1 (distance 1).
	var enemies := _cells([[0, 0], [1, 0], [0, 1], [2, 1]])
	# The back unit of column 2 is exposed (nobody in front of it) and also at distance 1: the tie
	# goes to the lowest column, (1, 0). (0, 1) is protected and (0, 0) is farther (distance 2).
	assert_eq(Grid.melee_target(Vector2i(2, 0), enemies, false), Vector2i(1, 0))


func test_closest_prefers_the_smallest_distance() -> void:
	var candidates := _cells([[0, 0], [2, 1]])
	# From column 0: (0,0) is at 0, (2,1) at 2 + 1 = 3.
	assert_eq(Grid.closest(Vector2i(0, 1), candidates), Vector2i(0, 0))
	assert_eq(Grid.distance(Vector2i(0, 1), Vector2i(2, 1)), 3)


func test_ties_go_to_the_lowest_column() -> void:
	assert_eq(Grid.melee_target(Vector2i(1, 0), _cells([[2, 0], [0, 0]]), false), Vector2i(0, 0))
	assert_eq(Grid.closest(Vector2i(1, 1), _cells([[2, 1], [0, 1]])), Vector2i(0, 1))


func test_the_back_row_counts_one_more() -> void:
	assert_eq(Grid.distance(Vector2i(1, 0), Vector2i(1, 1)), 1)
	assert_eq(Grid.distance(Vector2i(1, 0), Vector2i(2, 0)), 1)
	assert_eq(Grid.distance(Vector2i(0, 0), Vector2i(2, 1)), 3)


func test_melee_without_enemies_returns_none() -> void:
	assert_eq(Grid.melee_target(Vector2i(0, 0), _cells([]), false), NONE)


func test_stalker_can_hit_a_protected_back_unit() -> void:
	var enemies := _cells([[1, 0], [1, 1]])
	assert_eq(Grid.melee_target(Vector2i(1, 0), enemies, true), Vector2i(1, 0),
			"the Stalker still hits the front enemy of its column by default")
	assert_eq(Grid.reachable(enemies, true).size(), 2)


# --- area shapes ---------------------------------------------------------------------

func test_single_hits_the_target_only() -> void:
	assert_eq(Grid.area("single", Vector2i(1, 0), Vector2i(0, 0)), _cells([[1, 0]]))


func test_line_hits_the_target_row() -> void:
	assert_eq(Grid.area("line", Vector2i(1, 1), Vector2i(0, 0)), _cells([[0, 1], [1, 1], [2, 1]]))


func test_column_hits_the_target_column() -> void:
	assert_eq(Grid.area("column", Vector2i(2, 0), Vector2i(0, 0)), _cells([[2, 0], [2, 1]]))


func test_cross_hits_the_target_and_its_orthogonal_neighbours() -> void:
	assert_eq(Grid.area("cross", Vector2i(1, 0), Vector2i(0, 0)), _cells([[0, 0], [1, 0], [2, 0], [1, 1]]))
	assert_eq(Grid.area("cross", Vector2i(0, 1), Vector2i(0, 0)), _cells([[0, 0], [0, 1], [1, 1]]))


func test_adjacent_hits_the_target_and_its_left_and_right_neighbours() -> void:
	assert_eq(Grid.area("adjacent", Vector2i(0, 0), Vector2i(0, 0)), _cells([[0, 0], [1, 0]]))
	assert_eq(Grid.area("adjacent", Vector2i(1, 1), Vector2i(0, 0)), _cells([[0, 1], [1, 1], [2, 1]]))


func test_all_hits_the_whole_side_and_self_hits_the_caster() -> void:
	assert_eq(Grid.area("all", Vector2i(1, 0), Vector2i(0, 0)).size(), 6)
	assert_eq(Grid.area("self", Vector2i(1, 0), Vector2i(2, 1)), _cells([[2, 1]]))


func test_unknown_shape_hits_nothing() -> void:
	assert_eq(Grid.area("spiral", Vector2i(1, 0), Vector2i(0, 0)), _cells([]))


func test_units_hit_keeps_only_occupied_cells() -> void:
	var occupied := _cells([[0, 1], [2, 1], [2, 0]])
	assert_eq(Grid.units_hit("line", Vector2i(0, 1), Vector2i(0, 0), occupied), _cells([[0, 1], [2, 1]]))


# --- Stalker default target -----------------------------------------------------------

func test_stalker_targets_the_lowest_hp_back_row_enemy() -> void:
	var hp := {Vector2i(0, 0): 10, Vector2i(0, 1): 300, Vector2i(2, 1): 120}
	assert_eq(Grid.stalker_target(hp), Vector2i(2, 1), "back row first, even if a front enemy is weaker")


func test_stalker_falls_back_to_the_lowest_hp_front_row_enemy() -> void:
	var hp := {Vector2i(0, 0): 200, Vector2i(1, 0): 50, Vector2i(2, 0): 80}
	assert_eq(Grid.stalker_target(hp), Vector2i(1, 0))


func test_stalker_hp_ties_go_to_the_lowest_column() -> void:
	assert_eq(Grid.stalker_target({Vector2i(2, 1): 90, Vector2i(1, 1): 90}), Vector2i(1, 1))
	assert_eq(Grid.stalker_target({}), NONE)
