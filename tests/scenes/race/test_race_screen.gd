extends GutTest
## E17-14: the screen of the daily race.

const NOW := 1796083200

var _screen: RaceScreen
var _state: PlayerState
var _start := 0


func before_each() -> void:
	_screen = RaceScreen.new()
	_screen.clock = func() -> int: return NOW
	_screen.setup(DataLoader.new())
	add_child_autofree(_screen)
	var data := PlayerState.new_game(NOW).to_dict()
	for id: String in ["ember_fox", "granite_ram"]:
		data["monsters"][id] = {"level": 5, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	_state = PlayerState.from_dict(data)
	_state.add_currency("gold", 1000, NOW)
	_start = _state.get_currency("gold")
	_screen.show_state(_state)


func test_the_field_and_the_course_show_before_the_race() -> void:
	assert_eq(_screen.get_track().runner_count(), 6)
	assert_ne(_screen.get_course_text(), "")
	assert_true(_screen.get_launch_button().visible)
	assert_eq(int(_screen.get_bet_slider().max_value), 200)
	assert_eq(_screen.get_picker_rows().size(), 0)
	_screen.open_picker()
	assert_eq(_screen.get_picker_rows().size(), 2)


func test_picking_a_monster_changes_the_runner() -> void:
	var other := "ember_fox" if _screen.get_picked() == "granite_ram" else "granite_ram"
	_screen.pick(other)
	assert_eq(_screen.get_picked(), other)


func test_the_race_is_run_once_and_can_be_skipped() -> void:
	_screen.get_bet_slider().value = 100
	assert_string_contains(_screen.get_bet_text(), "100")
	_screen.launch()
	var rules := Race.load_from(DataLoader.new())
	var placing := rules.placing_of(_screen.get_picked(), GameDay.of(NOW))
	assert_eq(_state.get_currency("gold"), _start - 100 + rules.payout(100, placing))
	assert_false(_screen.get_launch_button().visible)
	if _screen.get_skip_button().visible:
		_screen.get_skip_button().pressed.emit()
	assert_false(_screen.get_track().is_running())
	assert_string_contains(_screen.get_bet_text(), "Arrivée")
	_screen.launch()
	assert_eq(_state.get_currency("gold"), _start - 100 + rules.payout(100, placing))


func test_the_winnings_stay_hidden_until_the_arrival() -> void:
	_screen.get_bet_slider().value = 100
	_screen.launch()
	if not _screen.get_track().is_running():
		pass_test("reduced motion")
		return
	assert_eq(_screen.get_gold_text(), NumberFormat.compact(_start - 100))
	_screen.get_skip_button().pressed.emit()
	assert_eq(_screen.get_gold_text(), NumberFormat.compact(_state.get_currency("gold")))


func test_the_winner_arrives_before_the_others() -> void:
	var track := _screen.get_track()
	_screen.launch()
	if not track.is_running():
		pass_test("reduced motion")
		return
	track.advance(RaceTrack.FIRST_SECONDS)
	var arrived := range(track.runner_count()).filter(
			func(lane: int) -> bool: return track.progress_of(lane) == 1.0)
	assert_eq(arrived.size(), 1)


func test_chances_show_before_the_bet_and_the_arrival_follows_the_core() -> void:
	assert_string_contains(_screen.get_chances_text(), "1er : ")
	assert_string_contains(_screen.get_chances_text(), "%")
	_screen.launch()
	var rules := Race.load_from(DataLoader.new())
	var placing: int = rules.view(_state, GameDay.of(NOW))["placing"]
	var track := _screen.get_track()
	track.finish()
	var arrived := "1er" if placing == 1 else "%de" % placing
	assert_string_contains(_screen.get_bet_text(), arrived)


func test_the_whole_screen_fits_above_the_navigation_bar() -> void:
	# 360x640 minus the bar: the height main.tscn gives to a screen.
	_screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_screen.size = Vector2(360, 554)
	await wait_process_frames(2)
	assert_lte(_screen.get_launch_button().get_global_rect().end.y - _screen.global_position.y, 554.0)


## #731: overtakes on the way, the winnings only at the arrival, and a replay is the same.
func test_the_runners_overtake_and_replay_the_same() -> void:
	var track := _screen.get_track()
	_screen.get_bet_slider().value = 100
	_screen.launch()
	if not track.is_running():
		pass_test("reduced motion")
		return
	assert_string_contains(_screen.get_place_text(), "Votre place : ")
	track.advance(RaceTrack.FIRST_SECONDS / 2.0)
	var halfway := range(6).map(func(lane: int) -> float: return track.progress_of(lane))
	track.start()
	track.advance(RaceTrack.FIRST_SECONDS / 2.0)
	assert_eq(range(6).map(func(lane: int) -> float: return track.progress_of(lane)), halfway)
	assert_false("Arrivée" in _screen.get_place_text())
	_screen.get_skip_button().pressed.emit()
	assert_string_contains(_screen.get_place_text(), "Arrivée")


## The seed says who leads: the placing does not show halfway.
func test_the_winner_sometimes_leads_and_sometimes_comes_back() -> void:
	var track := _screen.get_track()
	var winner_places := {}
	var last_places := {}
	for race_seed in 40:
		var runners := []
		for rank in range(1, 7):
			runners.append({"monster_id": "ember_fox", "element": "flame", "score": 1,
					"rank": rank, "mine": rank == 1})
		for mine in [1, 6]:
			for runner: Dictionary in runners:
				runner["mine"] = runner["rank"] == mine
			track.set_runners(runners, race_seed)
			track.start()
			track.advance(RaceTrack.FIRST_SECONDS / 2.0)
			(winner_places if mine == 1 else last_places)[track.current_place()] = true
	assert_true(winner_places.has(1), "it sometimes leads halfway")
	assert_gt(winner_places.size(), 2, "and often comes back")
	assert_gt(last_places.size(), 2)


func test_the_player_runner_is_drawn_over_the_others() -> void:
	var track := _screen.get_track()
	var mine: Node = track.get_child(track.get_child_count() - 1)
	assert_true(mine is MonsterPortrait)
