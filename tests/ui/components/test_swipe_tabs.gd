extends GutTest
## E10-39: what counts as a swipe.

var _swipe := SwipeTabs.new()


func _move(dx: float, dy := 0.0, msec := 300) -> int:
	_swipe.begin(Vector2(200, 300), 0)
	return _swipe.end(Vector2(200 + dx, 300 + dy), msec, 360.0)


func test_a_far_move_goes_to_the_next_or_previous() -> void:
	assert_eq(_move(-100), 1, "left")
	assert_eq(_move(100), -1, "right")


func test_a_short_slow_drag_is_not_a_swipe() -> void:
	assert_eq(_move(-60), 0)
	assert_eq(_move(-20, 0, 50), 0, "too short, however fast")


func test_a_fast_fling_counts_even_when_short() -> void:
	assert_eq(_move(-60, 0, 80), 1)


func test_a_mostly_vertical_move_is_not_a_swipe() -> void:
	assert_eq(_move(-110, 150), 0)


func test_a_cancelled_move_gives_nothing() -> void:
	_swipe.begin(Vector2(200, 300), 0)
	_swipe.cancel()
	assert_eq(_swipe.end(Vector2(0, 300), 100, 360.0), 0)
	assert_eq(_swipe.end(Vector2(0, 300), 100, 360.0), 0, "nothing was begun")
