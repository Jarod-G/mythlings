extends GutTest
## E17-8: the fishing screen (#660), bite and strike (#967), the bar (#994).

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
	_ticks = 1000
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


## Casts on `screen` and waits for the float to go under.
func _bite(screen := _screen) -> void:
	screen.tap()
	var delay := _fishing.bite_delay_ms(GameDay.of(NOW), 5 - screen.get_lit_fish())
	_ticks += FishingScreen.CAST_MS
	screen._process(0.0)
	_ticks += delay
	screen._process(0.0)


## Casts and pulls before the bite: the fish leaves.
func _miss(screen := _screen) -> void:
	screen.tap()
	_ticks += FishingScreen.CAST_MS
	screen._process(0.0)
	screen.tap()


## Plays the bar to its end: holding the zone, or never tapping.
func _fight(holds := true) -> void:
	for i in 3000:
		if _phase() != PondScene.Phase.PULL:
			return
		var bar := _screen.get_bar_view().get_bar()
		if holds and bar.marker() < bar.zone_center() and bar.velocity() <= 0.0:
			_screen.tap()
		_ticks += 16
		_screen._process(0.0)


## Bites, strikes after `reaction_ms` and lands the fish.
func _catch(reaction_ms: int) -> void:
	_bite()
	_ticks += reaction_ms
	_screen.tap()
	_fight()


func _phase() -> PondScene.Phase:
	return _screen.get_pond().get_phase()


func test_a_fresh_pond_shows_the_casts_and_the_shadows() -> void:
	assert_eq(_screen.get_casts_text(), "Lancers 5 / 5")
	assert_eq(_screen.get_action_button().text, "Lancer la ligne")
	assert_eq(_screen.get_hint_text(), "Touchez une ombre pour lancer la ligne")
	assert_eq(_screen.get_pond().get_shadows().size(), PondScene.SHADOWS)
	assert_eq(_screen.get_lit_fish(), 5)


func test_a_tap_casts_at_the_nearest_shadow() -> void:
	var shadows := _screen.get_pond().get_shadows()
	_screen.tap(shadows[0])
	assert_eq(_phase(), PondScene.Phase.CAST)
	assert_lt(_screen.get_pond().get_float().distance_to(shadows[0]), 60.0)
	_screen.tap()
	assert_eq(_phase(), PondScene.Phase.CAST, "a double tap is not a strike")


func test_the_float_dips_then_goes_under() -> void:
	_screen.tap()
	_ticks += FishingScreen.CAST_MS
	_screen._process(0.0)
	assert_eq(_phase(), PondScene.Phase.NIBBLE)
	assert_eq(_screen.get_hint_text(), "Attendez qu'il morde…")
	_ticks += _fishing.bite_delay_ms(GameDay.of(NOW), 0)
	_screen._process(0.0)
	assert_eq(_phase(), PondScene.Phase.BITE)
	assert_eq(_screen.get_action_button().text, "Ferrez !")


func test_a_quick_strike_and_a_held_zone_show_the_fish() -> void:
	_bite()
	_ticks += 100
	_screen.tap()
	assert_eq(_screen.get_word(), "Parfait !")
	assert_eq(_phase(), PondScene.Phase.PULL)
	assert_eq(_screen.get_reveal_name(), "", "nothing told before the fish is landed")
	assert_true(_screen.get_bar_view().visible)
	assert_eq(_screen.get_casts_text(), "Lancers 4 / 5", "spent at the strike")
	assert_eq(_screen.get_hint_text(), tr("ui.fishing.bar_hint"), "the first time")
	var area := _screen.get_tap_area()
	assert_true(area.visible)
	assert_almost_eq(area.get_global_rect().position.y, 320.0, 1.0, "the lower half")
	assert_almost_eq(area.get_global_rect().end.y, 640.0, 1.0)
	assert_lte(_screen.get_bar_view().get_global_rect().end.y, 640.0 * 0.56, "out of the thumb's way")
	_fight()
	assert_eq(_phase(), PondScene.Phase.SHOW)
	assert_false(_screen.get_bar_view().visible)
	assert_false(area.visible)
	assert_string_ends_with(_screen.get_reveal_name(), " !")
	assert_string_contains(_screen.get_reveal_rarity(), "nouveau !")
	assert_string_contains(_screen.get_reveal_reward(), "XP")
	assert_eq(_screen.get_casts_text(), "Lancers 4 / 5")
	var paid := 0
	for currency: String in FishingScreen.CURRENCIES:
		paid += _state.get_currency(currency) - PlayerState.new_game(0).get_currency(currency)
	assert_gt(paid, 0, "a catch pays")
	_screen.tap()
	assert_eq(_phase(), PondScene.Phase.SHOW, "too soon to close")
	_ticks += FishingScreen.SHOW_GUARD_MS
	_screen.tap()
	assert_eq(_phase(), PondScene.Phase.IDLE)
	assert_eq(_screen.get_reveal_name(), "")


func test_the_fish_leaps_before_it_is_shown() -> void:
	Motion.set_reduced(false)
	_catch(600)
	assert_eq(_phase(), PondScene.Phase.LEAP)
	_ticks += FishingScreen.LEAP_MS
	_screen._process(0.0)
	assert_eq(_phase(), PondScene.Phase.SHOW)
	assert_true(_screen.get_pond().is_splashing())


func test_a_lost_fight_snaps_the_line_and_pays_nothing() -> void:
	var before: Dictionary = _state.to_dict()["currencies"]
	_bite()
	_ticks += 100
	_screen.tap()
	_fight(false)
	assert_eq(_phase(), PondScene.Phase.SNAPPED)
	assert_true(_screen.get_pond().is_sad())
	assert_eq(_screen.get_word(), tr("ui.fishing.snapped"))
	assert_eq(_screen.get_reveal_reward(), tr("ui.fishing.snapped_kind"))
	assert_eq(_screen.get_reveal_name(), "", "the lost fish is never named")
	assert_eq(_state.to_dict()["currencies"], before)
	assert_eq(_screen.get_casts_text(), "Lancers 4 / 5")
	_ticks += FishingScreen.SHOW_GUARD_MS
	_screen.tap()
	assert_eq(_phase(), PondScene.Phase.IDLE)


func test_leaving_during_the_fight_loses_the_fish() -> void:
	_bite()
	_ticks += 100
	_screen.tap()
	_screen.hide()
	_screen._process(0.0)
	_screen.show()
	_screen.show_state(_state)
	assert_eq(_phase(), PondScene.Phase.IDLE)
	assert_false(_screen.get_tap_area().visible)
	assert_eq(_screen.get_casts_text(), "Lancers 4 / 5", "no second try")
	assert_eq(_state.get_fishing_log()["caught"], {})


func test_too_early_the_fish_leaves() -> void:
	_miss()
	assert_eq(_screen.get_word(), "Trop tôt…")
	assert_eq(_phase(), PondScene.Phase.IDLE)
	assert_eq(_screen.get_casts_text(), "Lancers 4 / 5")


func test_too_late_the_fish_leaves_by_itself() -> void:
	_bite()
	_ticks += _fishing.strike_window_ms() + 1
	_screen._process(0.0)
	assert_eq(_screen.get_word(), "Il est parti…")
	assert_eq(_screen.get_casts_text(), "Lancers 4 / 5")
	assert_eq(_state.get_fishing_log()["xp"], 0)


func test_leaving_in_the_middle_of_a_cast_spends_nothing() -> void:
	_screen.tap()
	_screen.hide()
	_screen._process(0.0)
	_screen.show()
	_screen.show_state(_state)
	assert_eq(_phase(), PondScene.Phase.IDLE)
	assert_eq(_screen.get_casts_text(), "Lancers 5 / 5")


func test_five_casts_end_the_day() -> void:
	for i in 5:
		_miss()
	assert_eq(_screen.get_casts_text(), "Lancers 0 / 5")
	assert_true(_screen.get_action_button().disabled)
	assert_eq(_screen.get_action_button().text, "Revenez demain")
	_screen.tap()
	assert_eq(_phase(), PondScene.Phase.IDLE, "nothing happens without a cast")


func test_the_book_shows_the_odds_and_the_unknown_fish_as_shapes() -> void:
	_screen.get_book_button().pressed.emit()
	var book := _screen.get_book()
	assert_true(book.visible)
	assert_eq(book.get_odds_texts(),
			["Commun 75 %", "Rare 21 %", "Épique 3,5 %", "Légendaire 0,5 %"])
	assert_eq(book.get_count_text(), "Collection 0 / 12")
	assert_eq(book.get_fish_texts().count("???"), 12)
	book.get_close_button().pressed.emit()
	assert_false(book.visible)
	_catch(100)
	_screen.get_book_button().pressed.emit()
	assert_eq(book.get_count_text(), "Collection 1 / 12")


func test_everything_fits_on_the_screen() -> void:
	_catch(100)
	await wait_process_frames(2)
	var area := Rect2(0, 0, 360, 640)
	for control: Control in [_screen.get_action_button(), _screen.get_book_button(),
			_screen.get_back_button()]:
		assert_true(area.encloses(control.get_global_rect()), control.name)
	_screen.get_book_button().pressed.emit()
	await wait_process_frames(2)
	assert_true(area.encloses(_screen.get_book().get_close_button().get_global_rect()))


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
	main.get_fishing().ticks = func() -> int: return _ticks
	_miss(main.get_fishing())
	main.get_fishing().back_requested.emit()
	await wait_process_frames(2)
	assert_true(events.visible)
	assert_string_contains(events.get_card_text("fishing"), "4 / 5 lancers")


## Player report of 29/12: with no cast left, the text of the button pushed the screen out.
func test_the_screen_fits_its_width_with_no_cast_left() -> void:
	for i in 5:
		_fishing.strike(_state, 200, NOW)
	_screen.show_state(_state)
	await wait_process_frames(2)
	assert_eq(_screen.get_lit_fish(), 0)
	assert_lte(_screen.get_combined_minimum_size().x, 360.0)
	assert_lte(_screen.get_action_button().get_global_rect().end.x, 360.0)
