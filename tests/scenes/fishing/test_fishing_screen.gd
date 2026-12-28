extends GutTest
## E17-8: the fishing screen (#660).

const MAIN := "res://scenes/main.tscn"
# 2026-12-07 12:00 UTC.
const NOW := 1796644800

var _screen: FishingScreen
var _state: PlayerState
var _fishing: Fishing
var _ticks := 0
var _backs := 0


func before_each() -> void:
	Motion.set_reduced(true)
	_state = PlayerState.new_game(NOW)
	var loader := DataLoader.new()
	_fishing = Fishing.load_from(loader)
	_screen = FishingScreen.new()
	_screen.clock = func() -> int: return NOW
	_screen.ticks = func() -> int: return _ticks
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_screen)
	_screen.setup(loader)
	_screen.back_requested.connect(func() -> void: _backs += 1)
	_screen.show_state(_state)
	await wait_process_frames(2)


func after_each() -> void:
	Motion.set_reduced(false)


## Hold time that puts the line `offset` per mille from the target of the cast shown.
func _hold_for(offset: int) -> int:
	var target: int = _screen.get_gauge().get_zones()["target"]
	return ceili((target + offset) * 0.9)


func test_a_fresh_pond_shows_the_casts_and_a_target_zone() -> void:
	assert_eq(_screen.get_casts_text(), "Lancers 5 / 5")
	var zones := _screen.get_gauge().get_zones()
	assert_between(zones["target"], 300, 850)
	assert_false(_screen.get_hold_button().disabled)
	assert_eq(_screen.get_hint_text(), "Maintenez, puis relâchez dans la zone")


func test_releasing_on_the_target_is_perfect_and_pays() -> void:
	_screen.release(_hold_for(0))
	assert_eq(_screen.get_reveal_title(), "Parfait !")
	assert_true(_screen.is_revealed())
	assert_not_null(_screen.get_reveal_icon())
	assert_eq(_screen.get_casts_text(), "Lancers 4 / 5")
	var paid := 0
	for currency: String in ["gold", "cloth", "mist_thread", "awakening_shards"]:
		paid += _state.get_currency(currency) - PlayerState.new_game(0).get_currency(currency)
	assert_gt(paid, 0, "a catch pays")
	assert_string_contains(_screen.get_reveal_page_text(), "Nouveau poisson !")
	assert_eq(_screen.get_level_text(), "Pêche niveau 1")


func test_a_release_off_the_zones_catches_nothing() -> void:
	var target: int = _screen.get_gauge().get_zones()["target"]
	_screen.release(0 if target > 250 else 900)
	assert_eq(_screen.get_reveal_title(), "Rien n'a mordu…")
	assert_null(_screen.get_reveal_icon())
	assert_eq(_screen.get_casts_text(), "Lancers 4 / 5")


func test_a_good_release_comes_with_a_named_item() -> void:
	var offset := 60 if _screen.get_gauge().get_zones()["target"] <= 800 else -60
	_screen.release(_hold_for(offset))
	assert_eq(_screen.get_reveal_title(), "Belle prise !")
	assert_string_contains(_screen.get_reveal_name(), "+")


func test_holding_the_button_moves_the_marker_and_release_casts() -> void:
	var button := _screen.get_hold_button()
	_ticks = 1000
	button.button_down.emit()
	assert_true(_screen.is_holding())
	assert_eq(_screen.get_hint_text(), "Relâchez !")
	_ticks = 1450
	_screen._process(0.0)
	assert_eq(_screen.get_gauge().get_marker(), _fishing.position_at(450))
	_ticks = 1000 + _hold_for(0)
	button.button_up.emit()
	assert_false(_screen.is_holding())
	assert_eq(_screen.get_reveal_title(), "Parfait !")
	assert_eq(_screen.get_casts_text(), "Lancers 4 / 5")


func test_each_cast_has_its_own_gauge_and_five_end_the_day() -> void:
	var first: int = _screen.get_gauge().get_zones()["target"]
	_screen.release(0)
	var second: int = _screen.get_gauge().get_zones()["target"]
	assert_eq(second, _fishing.gauge(GameDay.of(NOW), 1)["target"])
	assert_eq(first, _fishing.gauge(GameDay.of(NOW), 0)["target"])
	for i in 4:
		_screen.release(0)
	assert_eq(_screen.get_casts_text(), "Lancers 0 / 5")
	assert_true(_screen.get_hold_button().disabled)
	assert_eq(_screen.get_hint_text(), "Plus de lancers. Revenez demain.")
	assert_eq(_screen.get_gauge().get_zones(), {})
	_screen.release(0)
	assert_eq(_screen.get_casts_text(), "Lancers 0 / 5", "nothing happens without a cast")


func test_back_asks_for_the_events_tab() -> void:
	_screen.get_back_button().pressed.emit()
	assert_eq(_backs, 1)


func test_the_events_card_counts_the_casts_and_opens_the_pond() -> void:
	var main: Control = load(MAIN).instantiate()
	main.player = _state
	main.clock = func() -> int: return NOW
	main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(main)
	await wait_process_frames(2)
	main.show_tab("events")
	var events: EventsScreen = main.get_events()
	events.show_tab("daily")
	assert_true("fishing" in events.get_shown_ids())
	assert_string_contains(events.get_card_text("fishing"), "5 / 5 lancers")
	assert_true(events.has_badge("fishing"))
	events.get_card("fishing").pressed.emit()
	await wait_process_frames(2)
	assert_true(main.get_fishing().visible)
	main.get_fishing().release(0)
	main.get_fishing().back_requested.emit()
	await wait_process_frames(2)
	assert_true(events.visible)
	assert_string_contains(events.get_card_text("fishing"), "4 / 5 lancers")


## #717: the rod bends with the gauge, a fish per cast left, everything inside the screen.
func test_the_pond_follows_the_gauge_and_counts_the_casts() -> void:
	assert_eq(_screen.get_lit_fish(), 5)
	_ticks = 1000
	_screen.get_hold_button().button_down.emit()
	_ticks = 1450
	_screen._process(0.0)
	assert_gt(_screen.get_pond().get_tension(), 0.0)
	_screen.get_hold_button().button_up.emit()
	assert_eq(_screen.get_pond().get_tension(), 0.0)
	assert_eq(_screen.get_lit_fish(), 4)
	await wait_process_frames(2)
	var area := Rect2(0, 0, 360, 640)
	for control: Control in [_screen.get_hold_button(), _screen.get_gauge(), _screen.get_back_button()]:
		assert_true(area.encloses(control.get_global_rect()), control.name)
	assert_gte(_screen.get_hold_button().size.y, 44.0)


func test_a_miss_does_not_splash_with_reduced_motion() -> void:
	var target: int = _screen.get_gauge().get_zones()["target"]
	_screen.release(0 if target > 250 else 900)
	assert_false(_screen.get_pond().is_splashing())
	Motion.set_reduced(false)
	_screen.release(0 if _screen.get_gauge().get_zones()["target"] > 250 else 900)
	assert_true(_screen.get_pond().is_splashing())


func test_the_gauge_stays_put_while_the_player_aims() -> void:
	var before := _screen.get_gauge().get_global_rect()
	_ticks = 1000
	_screen.get_hold_button().button_down.emit()
	await wait_process_frames(2)
	assert_eq(_screen.get_gauge().get_global_rect(), before)
	_screen.get_hold_button().button_up.emit()
	await wait_process_frames(2)
	assert_eq(_screen.get_gauge().get_global_rect(), before)
