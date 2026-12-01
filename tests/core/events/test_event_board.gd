extends GutTest
## E11-10: the events of `events.csv`, their state and their next reset.

## 2026-12-01 12:00 UTC, a Tuesday, 13:00 in Paris.
const NOW := 1796126400
const HOUR := 3600

var _loader: DataLoader
var _board: EventBoard


func before_each() -> void:
	_loader = DataLoader.new()
	_board = EventBoard.load_from(_loader)


func _entry(id: String, rank := 10, chapters := 1) -> Dictionary:
	for entry: Dictionary in _board.entries(rank, chapters, NOW):
		if entry["id"] == id:
			return entry
	return {}


func test_the_data_lists_the_events_in_order() -> void:
	assert_eq(_loader.errors, PackedStringArray())
	var ids: Array = _board.entries(1, 0, NOW).map(func(e: Dictionary) -> String: return e["id"])
	assert_eq(ids, ["well", "echo", "titan", "balanced_titan", "seasonal_well", "limited"])


func test_a_built_unlocked_event_is_open() -> void:
	var echo := _entry("echo")
	assert_true(echo["open"])
	assert_false(echo["locked"])
	assert_eq(echo["screen"], "echo")


func test_a_locked_event_is_not_open_and_has_no_countdown() -> void:
	var echo := _entry("echo", 9)
	assert_false(echo["open"])
	assert_true(echo["locked"])
	assert_eq(echo["reset_in"], 0)


func test_an_event_without_a_screen_is_never_open() -> void:
	assert_false(_entry("balanced_titan", 99, 9)["open"])
	assert_false(_entry("balanced_titan", 99, 9)["locked"])
	assert_true(_entry("balanced_titan", 99, 0)["locked"])
	assert_false(_entry("limited")["open"])
	assert_false(_entry("limited")["locked"])


func test_countdowns_follow_the_reset_of_the_event() -> void:
	# Next 04:00 in Paris: Wednesday 03:00 UTC; next Monday: the 7th.
	assert_eq(_entry("echo")["reset_in"], 15 * HOUR)
	assert_eq(_entry("titan")["reset_in"], 5 * 24 * HOUR + 15 * HOUR)
	assert_eq(_entry("well")["reset_in"], 0)


func test_a_bad_row_is_reported_and_left_out() -> void:
	var board := EventBoard.new(_loader, {
		"a": {"id": "a", "screen": "", "mode": "", "reset": "yearly"},
		"b": {"id": "b", "screen": "", "mode": "nope", "reset": ""},
	}, UnlockRules.load_from(_loader))
	assert_eq(board.entries(1, 0, NOW), [])
	assert_eq(_loader.errors.size(), 2, "%s" % [_loader.errors])
