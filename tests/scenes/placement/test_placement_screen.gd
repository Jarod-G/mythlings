extends GutTest
## E2-2: placement screen: two bands, tap-tap, drag & drop, undo, confirm, touch target sizes.

const SCENE := "res://scenes/placement/placement_screen.tscn"
const MIN_TARGET := 48.0
const MIN_GAP := 8.0

var _screen: PlacementScreen


func before_each() -> void:
	_screen = load(SCENE).instantiate()
	add_child_autofree(_screen)
	var roster: Array[Dictionary] = []
	for id in ["ember_fox", "granite_ram", "lantern_wisp", "tide_sprite", "storm_hare"]:
		roster.append({"monster_id": id, "level": 1})
	_screen.setup(roster, {"ember_fox": "flame", "granite_ram": "rock"})


func _tap_tap(index: int, row: int, col: int) -> void:
	_screen.tap(_screen.get_bench_slot(index) if not _screen.board.is_placed(index) \
			else _screen.get_cell(_screen.board.cell_of(index).x, _screen.board.cell_of(index).y))
	_screen.tap(_screen.get_cell(row, col))


func test_front_and_back_rows_are_on_two_bands() -> void:
	var front := _screen.get_cell(0, 0).get_parent().get_parent()
	var back := _screen.get_cell(1, 0).get_parent().get_parent()
	assert_ne(front, back)
	assert_is(front, PanelContainer)
	assert_is(back, PanelContainer)
	for col in 3:
		assert_eq(_screen.get_cell(0, col).get_parent().get_parent(), front)
		assert_eq(_screen.get_cell(1, col).get_parent().get_parent(), back)


func test_tap_tap_places_a_monster() -> void:
	_screen.tap(_screen.get_bench_slot(0))
	assert_eq(_screen.get_selected(), 0)
	_screen.tap(_screen.get_cell(1, 2))
	assert_eq(_screen.board.monster_at(1, 2), 0)
	assert_eq(_screen.get_selected(), -1)
	assert_eq(_screen.get_cell(1, 2).index, 0)
	assert_eq(_screen.get_cell(1, 2).get_badge().element_id, "flame")
	assert_eq(_screen.get_bench_slot(0).index, -1, "the bench slot is empty")


func test_tap_on_the_bench_sends_a_placed_monster_back() -> void:
	_tap_tap(1, 0, 0)
	_screen.tap(_screen.get_cell(0, 0))
	_screen.tap(_screen.get_bench_slot(1))
	assert_false(_screen.board.is_placed(1))


func test_second_tap_on_the_same_monster_cancels() -> void:
	_screen.tap(_screen.get_bench_slot(2))
	_screen.tap(_screen.get_bench_slot(2))
	assert_eq(_screen.get_selected(), -1)
	assert_eq(_screen.board.placed_count(), 0)


func test_drop_snaps_the_monster_to_the_cell() -> void:
	var cell := _screen.get_cell(0, 1)
	var data: Variant = _screen.get_bench_slot(3).drag_data()
	assert_true(cell._can_drop_data(Vector2(5, 70), data))
	cell._drop_data(Vector2(5, 70), data)
	assert_eq(_screen.board.monster_at(0, 1), 3)
	assert_eq(cell.get_badge().position, (cell.size - cell.get_badge().size) / 2.0, "centered")


func test_empty_slot_starts_no_drag() -> void:
	assert_null(_screen.get_cell(0, 0).drag_data())


func test_drag_preview_is_above_the_finger() -> void:
	var preview := PlacementSlot.make_drag_preview("flame")
	var badge: Control = preview.get_child(0)
	assert_lt(badge.position.y + badge.size.y, 0.0, "the whole badge is above the touch point")
	assert_almost_eq(badge.position.x + badge.size.x / 2.0, 0.0, 0.01, "centered on the finger")
	preview.free()


func test_undo_button_reverts_the_last_placement() -> void:
	assert_true(_screen.get_undo_button().disabled)
	_tap_tap(0, 0, 0)
	_tap_tap(1, 0, 1)
	assert_false(_screen.get_undo_button().disabled)
	_screen.get_undo_button().pressed.emit()
	assert_false(_screen.board.is_placed(1))
	assert_eq(_screen.board.monster_at(0, 0), 0)


func test_confirm_hands_the_team_over_once_complete() -> void:
	watch_signals(_screen)
	assert_true(_screen.get_confirm_button().disabled)
	var cells := [Vector2i(0, 0), Vector2i(0, 1), Vector2i(0, 2), Vector2i(1, 1), Vector2i(1, 2)]
	for i in cells.size():
		_tap_tap(i, cells[i].x, cells[i].y)
	assert_false(_screen.get_confirm_button().disabled)
	_screen.get_confirm_button().pressed.emit()
	assert_signal_emitted(_screen, "team_confirmed")
	var team: Array = get_signal_parameters(_screen, "team_confirmed")[0]
	assert_eq(team.size(), 5)
	assert_eq(team[3], {"monster_id": "tide_sprite", "level": 1, "row": 1, "col": 1})


func test_touch_targets_are_big_enough_and_spaced() -> void:
	await wait_process_frames(2)
	var rows: Array[Array] = [[], [], []]
	for col in 3:
		rows[0].append(_screen.get_cell(0, col))
		rows[1].append(_screen.get_cell(1, col))
	for i in 5:
		rows[2].append(_screen.get_bench_slot(i))
	var targets: Array[Control] = []
	for row in rows:
		for i in row.size():
			var rect: Rect2 = row[i].get_global_rect()
			assert_gte(rect.size.x, MIN_TARGET)
			assert_gte(rect.size.y, MIN_TARGET)
			targets.append(row[i])
	targets.append(_screen.get_undo_button())
	targets.append(_screen.get_confirm_button())
	for a in targets.size():
		for b in range(a + 1, targets.size()):
			var gap := _gap(targets[a].get_global_rect(), targets[b].get_global_rect())
			assert_gte(gap, MIN_GAP, "%s / %s" % [targets[a].name, targets[b].name])


## Distance between two rects (0 when they overlap): the larger of the x and y gaps.
func _gap(a: Rect2, b: Rect2) -> float:
	var dx := maxf(b.position.x - a.end.x, a.position.x - b.end.x)
	var dy := maxf(b.position.y - a.end.y, a.position.y - b.end.y)
	return maxf(dx, dy)
