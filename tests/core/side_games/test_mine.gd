extends GutTest
## E17-3: the mine "Les Galeries oubliées" (#655).

# 2026-12-07 12:00 UTC, a Monday.
const MONDAY := 1796644800
const DAY := 86400

var _mine: Mine
var _state: PlayerState


func before_each() -> void:
	var loader := DataLoader.new()
	_mine = Mine.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())
	_state = PlayerState.new_game(MONDAY)


func _view(now := MONDAY) -> Dictionary:
	return _mine.view(_state, GameDay.of(now))


## Stores a mine of this week with `changes` over a fresh one.
func _set_mine(changes: Dictionary) -> void:
	var entry := _view()
	entry.merge(changes, true)
	assert_eq(_state.save_side_game(Mine.GAME_ID, entry, {}, [], MONDAY), PackedStringArray())


func test_a_week_has_one_layout_for_everyone() -> void:
	assert_eq(_mine.layout("2026-W50"), _mine.layout("2026-W50"))
	assert_ne(_mine.layout("2026-W50"), _mine.layout("2026-W51"))
	var grid := _mine.layout("2026-W50")
	assert_eq(grid.size(), 84)
	assert_eq(grid[_mine.chest_cell()], {"hard": false, "content": "chest"})


func test_a_cell_is_dug_from_the_top_or_next_to_an_open_one() -> void:
	assert_true(_mine.is_diggable(_view(), 3))
	assert_false(_mine.is_diggable(_view(), 10))
	assert_eq(_mine.dig(_state, 3, MONDAY)["errors"], PackedStringArray())
	assert_true(_mine.is_diggable(_view(), 10))
	assert_false(_mine.is_diggable(_view(), 3), "already open")
	assert_false(_mine.dig(_state, 30, MONDAY)["errors"].is_empty())


func test_a_hard_rock_takes_two_picks_and_no_pick_no_dig() -> void:
	var grid := _mine.layout(_view()["week"])
	var hard := range(7).filter(func(i: int) -> bool: return grid[i]["hard"])
	var soft := range(7).filter(func(i: int) -> bool: return not grid[i]["hard"])
	_mine.dig(_state, soft[0], MONDAY)
	assert_eq(_view()["picks"], 11)
	# Some week has a hard rock on the top row.
	var now := MONDAY
	while hard.is_empty():
		now += 7 * DAY
		grid = _mine.layout(_view(now)["week"])
		hard = range(7).filter(func(i: int) -> bool: return grid[i]["hard"])
	var before: int = _view(now)["picks"]
	_mine.dig(_state, hard[0], now)
	assert_eq(_view(now)["picks"], before - 2)
	_set_mine({"picks": 0})
	assert_false(_mine.dig(_state, 0, MONDAY)["errors"].is_empty())


func test_unused_picks_carry_over_up_to_the_cap() -> void:
	_mine.dig(_state, 0, MONDAY)
	var left: int = _view()["picks"]
	assert_eq(_view(MONDAY + DAY)["picks"], left + 12)
	assert_eq(_view(MONDAY + 5 * DAY)["picks"], 36)
	assert_eq(_view(MONDAY - DAY)["picks"], left, "a clock set back gives nothing")


func test_monday_resets_the_grid_but_keeps_picks_and_tools() -> void:
	_set_mine({"opened": [0, 1], "chest_taken": true, "picks": 3,
			"tools": {"dynamite": 1, "drill": 0, "lantern": 2}})
	var next := _view(MONDAY + 7 * DAY)
	assert_eq(next["opened"], [])
	assert_false(next["chest_taken"])
	assert_eq(next["picks"], 36)
	assert_eq(next["tools"], {"dynamite": 1, "drill": 0, "lantern": 2})


func test_dynamite_opens_three_by_three() -> void:
	_set_mine({"opened": [3], "tools": {"dynamite": 1, "drill": 0, "lantern": 0}})
	var result := _mine.use_tool(_state, "dynamite", 10, MONDAY)
	assert_eq(result["errors"], PackedStringArray())
	assert_eq_deep(result["opened"], [2, 4, 9, 10, 11, 16, 17, 18])
	assert_eq(_view()["picks"], 12, "no pick spent")
	assert_false(_mine.use_tool(_state, "drill", 24, MONDAY)["errors"].is_empty())


func test_drill_opens_the_column_but_not_the_sealed_chest() -> void:
	_set_mine({"tools": {"dynamite": 0, "drill": 1, "lantern": 0}})
	var result := _mine.use_tool(_state, "drill", 3, MONDAY)
	assert_eq(result["opened"].size(), 11)
	assert_false(_mine.chest_cell() in _view()["opened"])


func test_lantern_reveals_neighbours_without_digging() -> void:
	_set_mine({"tools": {"dynamite": 0, "drill": 0, "lantern": 1}})
	var result := _mine.use_tool(_state, "lantern", 3, MONDAY)
	assert_eq(result["errors"], PackedStringArray())
	assert_eq(result["opened"], [])
	assert_eq_deep(_view()["revealed"], [2, 3, 4, 9, 10, 11])
	assert_eq(_view()["opened"], [])


func test_what_cells_hold_is_credited() -> void:
	var grid := _mine.layout(_view()["week"])
	var gold := _state.get_currency("gold")
	var expected := 0
	_set_mine({"picks": 36, "tools": {"dynamite": 0, "drill": 7, "lantern": 0}})
	var pages := 0
	for column in 7:
		var result := _mine.use_tool(_state, "drill", column, MONDAY)
		expected += result["rewards"].get("gold", 0)
		pages += result["found"].get("page", 0)
	assert_eq(_state.get_currency("gold"), gold + expected)
	assert_gt(expected, 0)
	assert_eq(_state.get_book_pages().size(), pages)
	assert_eq(grid.filter(func(c: Dictionary) -> bool: return c["content"] == "page").size(), 1)


func test_the_chest_opens_after_the_seal_and_pays() -> void:
	var opened := range(63)
	_set_mine({"opened": opened})
	assert_false(_mine.is_diggable(_view(), _mine.chest_cell()), "not next to an open cell")
	_set_mine({"opened": opened + [73]})
	var shards := _state.get_currency("awakening_shards")
	var result := _mine.dig(_state, _mine.chest_cell(), MONDAY)
	assert_eq(result["errors"], PackedStringArray())
	assert_true(_view()["chest_taken"])
	assert_gt(_state.get_currency("awakening_shards"), shards)


func test_daily_picks_reach_the_chest_on_day_six_or_seven() -> void:
	for week in 10:
		var start := MONDAY + week * 7 * DAY
		_state = PlayerState.new_game(start)
		assert_between(_day_of_chest(start), 6, 7, "week %d" % week)


## A player heading down the middle, then digging row by row until the seal breaks: the day of the
## week the chest is taken, without tools.
func _day_of_chest(start: int) -> int:
	for day in 7:
		var now := start + day * DAY
		while not _view(now)["chest_taken"]:
			var cell := _next_cell(_view(now))
			if not _mine.dig(_state, cell, now)["errors"].is_empty():
				break
		if _view(now)["chest_taken"]:
			return day + 1
	return 8


func _next_cell(entry: Dictionary) -> int:
	if _mine.is_diggable(entry, _mine.chest_cell()):
		return _mine.chest_cell()
	for row in 11:
		if _mine.is_diggable(entry, row * 7 + 3):
			return row * 7 + 3
	for cell in 84:
		if cell != _mine.chest_cell() and _mine.is_diggable(entry, cell):
			return cell
	return -1


func test_the_screen_reads_the_picks_and_the_depth() -> void:
	assert_eq([_mine.picks_per_day(), _mine.pick_cap()], [12, 36])
	assert_eq(_mine.row_reached(_view()), 0)
	_set_mine({"opened": [3, 10, 31]})
	assert_eq(_mine.row_reached(_view()), 5)
