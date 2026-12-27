extends GutTest
## #899: whether a region Titan not yet beaten would raise the level cap.

const NOW := 1796083200

var _leveling: Leveling


func before_all() -> void:
	_leveling = Leveling.load_from(DataLoader.new())


func _state(beaten: Array) -> PlayerState:
	var state := PlayerState.new_game(NOW)
	for id: String in beaten:
		state.record_level_stars(id, 1, NOW)
	return state


func test_a_titan_raises_the_cap_when_nothing_higher_holds_it() -> void:
	assert_true(_leveling.titan_would_raise(_state([]), _leveling.titan_cap(0)))
	assert_false(_leveling.titan_would_raise(_state([]), PlayerState.LEVEL_MAX))


func test_it_agrees_with_the_titan_that_would_raise_it() -> void:
	for state: PlayerState in [_state([]), _state(["dunes_20"])]:
		for cap: int in [0, PlayerState.LEVEL_MAX]:
			assert_eq(_leveling.titan_would_raise(state, cap), _leveling.raising_titan(state, cap) != "")
