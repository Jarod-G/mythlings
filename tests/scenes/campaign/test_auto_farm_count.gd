extends GutTest
## E10-50: what the auto mode counts and when it stops.

var _auto := AutoFarm.new()


func _begin() -> void:
	_auto.begin("dunes_01", [{"monster_id": "ember_fox", "row": 0, "col": 0}] as Array[Dictionary])


func test_wins_go_on_and_sum_the_gains() -> void:
	_begin()
	assert_eq(_auto.record([{"kind": "currency", "id": "gold", "amount": 24}], true), "")
	assert_eq(_auto.record([{"kind": "currency", "id": "gold", "amount": 24},
			{"kind": "currency", "id": "souls", "amount": 10}], true), "")
	assert_true(_auto.is_on())
	assert_eq(_auto.get_runs(), 2)
	assert_eq(_auto.get_gain("gold"), 48)
	assert_eq(_auto.get_gain("souls"), 10)
	assert_string_contains(_auto.gains_text(), "48")


func test_a_defeat_stops_it_and_still_counts() -> void:
	_begin()
	assert_eq(_auto.record([], false), AutoFarm.DEFEAT)
	assert_false(_auto.is_on())
	assert_eq(_auto.get_runs(), 1)


func test_a_new_monster_stops_it_but_a_known_one_does_not() -> void:
	_begin()
	assert_eq(_auto.record([{"kind": "capture", "monster_id": "tide_sprite", "new": false,
			"fragments": 3}], true), "")
	assert_eq(_auto.record([{"kind": "capture", "monster_id": "tide_sprite", "new": true,
			"fragments": 0}], true), AutoFarm.CAPTURE)
	assert_false(_auto.is_on())


func test_stopping_keeps_the_reason_and_counts_nothing_after() -> void:
	_begin()
	_auto.stop()
	assert_eq(_auto.get_reason(), AutoFarm.PLAYER)
	assert_eq(_auto.record([{"kind": "currency", "id": "gold", "amount": 9}], true), "")
	assert_eq(_auto.get_runs(), 0)


func test_the_team_is_kept_for_every_run() -> void:
	_begin()
	assert_eq(_auto.get_team().size(), 1)
	assert_eq(_auto.get_level(), "dunes_01")


## #1021: 15 fights for one touch, then a pause.
func test_it_pauses_after_the_fights_of_one_touch_and_goes_on_when_asked() -> void:
	var kept: Array[bool] = []
	_auto.keep_on = func(on: bool) -> void: kept.append(on)
	_begin()
	assert_eq(_auto.per_touch, 15)
	var gold := [{"kind": "currency", "id": "gold", "amount": 2}]
	for i in 14:
		_auto.record(gold, true)
	assert_false(_auto.is_paused())
	assert_false(_auto.rest(), "nothing to rest from")
	_auto.record(gold, true)
	assert_true(_auto.is_paused())
	_auto.record(gold, true)
	assert_eq(_auto.get_runs(), 15, "no fight past the pause")
	assert_eq(_auto.get_gain("gold"), 30, "each gain once")
	assert_eq(kept, [true] as Array[bool], "held until the pause shows")
	assert_true(_auto.rest())
	assert_false(_auto.rest(), "once")
	assert_eq(kept, [true, false] as Array[bool])
	_auto.go_on()
	assert_false(_auto.is_paused())
	assert_eq(_auto.get_limit(), 30)
	_auto.record(gold, true)
	assert_eq(_auto.get_runs(), 16)
	assert_eq(_auto.get_gain("gold"), 32)
	assert_eq(kept, [true, false, true] as Array[bool])


func test_stopping_a_paused_run_keeps_the_count_and_releases_the_screen_once() -> void:
	var kept: Array[bool] = []
	_auto.keep_on = func(on: bool) -> void: kept.append(on)
	_begin()
	for i in 15:
		_auto.record([], true)
	_auto.rest()
	_auto.stop()
	_auto.go_on()
	assert_false(_auto.is_on())
	assert_eq(_auto.get_runs(), 15)
	assert_eq(kept, [true, false] as Array[bool])
