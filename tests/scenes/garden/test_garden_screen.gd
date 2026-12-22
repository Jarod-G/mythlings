extends GutTest
## E17-10: the garden screen (#662).

const MAIN := "res://scenes/main.tscn"
# 2026-12-07 12:00 UTC.
const NOW := 1796644800
const HOUR := 3600

var _screen: GardenScreen
var _state: PlayerState
var _now := NOW
var _backs := 0


func before_each() -> void:
	Motion.set_reduced(true)
	_now = NOW
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 1
	data["currencies"]["gold"] = 1000
	data["currencies"]["cloth"] = 10
	_state = PlayerState.from_dict(data)
	var loader := DataLoader.new()
	_screen = GardenScreen.new()
	_screen.clock = func() -> int: return _now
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


func _plant(plot: int, seed_id: String) -> void:
	_screen.get_plot(plot).pressed.emit()
	_screen.get_seed_button(seed_id).pressed.emit()


func test_five_plots_three_open_at_rank_one() -> void:
	assert_eq(_screen.get_plots().size(), 5)
	for i in 3:
		assert_eq(_screen.get_plot(i).get_stage(), GardenPlot.Stage.EMPTY, str(i))
	assert_eq(_screen.get_plot(3).get_stage(), GardenPlot.Stage.LOCKED)
	assert_eq(_screen.get_plot(3).get_label_text(), "Rang 20")
	_screen.get_plot(3).pressed.emit()
	assert_eq(_screen.get_hint_text(), "Cette parcelle s'ouvre au rang 20.")


func test_an_empty_plot_offers_the_seeds_with_their_cost() -> void:
	_screen.get_plot(0).pressed.emit()
	assert_not_null(_screen.get_sheet())
	assert_false(_screen.get_seed_button("sun_bulb").disabled)
	assert_false(_screen.get_seed_button("mist_lily").disabled, "6 cloth, 10 held")
	_screen.get_sheet().get_button(0).pressed.emit()
	await wait_process_frames(2)
	assert_null(_screen.get_sheet())


func test_a_seed_too_dear_cannot_be_chosen() -> void:
	_state.spend_currency("cloth", 10, NOW)
	_screen.get_plot(0).pressed.emit()
	assert_true(_screen.get_seed_button("mist_lily").disabled)


func test_planting_pays_the_cost_and_shows_the_time_left() -> void:
	_plant(0, "sun_bulb")
	assert_eq(_state.get_currency("gold"), 950)
	assert_eq(_screen.get_plot(0).get_stage(), GardenPlot.Stage.SPROUT)
	assert_eq(_screen.get_plot(0).get_label_text(), "2 h 00")
	assert_eq(_screen.get_hint_text(), "Graine plantée.")
	assert_eq(_screen.get_chip("gold").get_amount_text(), "950")
	_screen.get_plot(0).pressed.emit()
	assert_null(_screen.get_sheet(), "a growing plot opens no sheet")
	assert_eq(_screen.get_hint_text(), "Ça pousse encore : prêt dans 2 h 00.")


func test_the_plant_grows_then_is_ripe_and_harvested() -> void:
	_plant(1, "sun_bulb")
	_now += int(1.5 * HOUR)
	_screen.show_state(_state)
	assert_eq(_screen.get_plot(1).get_stage(), GardenPlot.Stage.PLANT)
	assert_eq(_screen.get_plot(1).get_label_text(), "30 min")
	_now += HOUR
	_screen.show_state(_state)
	assert_eq(_screen.get_plot(1).get_stage(), GardenPlot.Stage.RIPE)
	assert_eq(_screen.get_plot(1).get_label_text(), "Récolter")
	_screen.get_plot(1).pressed.emit()
	assert_eq(_state.get_currency("gold"), 950 + 120)
	assert_eq(_screen.get_plot(1).get_stage(), GardenPlot.Stage.EMPTY)
	assert_eq(_screen.get_hint_text(), "Récolte faite ! +120")
	assert_not_null(_screen.get_reward_icon())


func test_back_asks_for_the_events_tab() -> void:
	_screen.get_back_button().pressed.emit()
	assert_eq(_backs, 1)


func test_the_events_card_follows_the_garden_and_opens_it() -> void:
	var main: Control = load(MAIN).instantiate()
	main.player = _state
	main.clock = func() -> int: return _now
	main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(main)
	await wait_process_frames(2)
	main.show_tab("events")
	var events: EventsScreen = main.get_events()
	events.show_tab("daily")
	assert_true("garden" in events.get_shown_ids())
	assert_string_contains(events.get_card_text("garden"), "Rien de planté")
	assert_false(events.has_badge("garden"))
	var garden := Garden.load_from(DataLoader.new())
	assert_eq(garden.plant(_state, 0, "sun_bulb", _now), PackedStringArray())
	events.show_state(_state)
	assert_string_contains(events.get_card_text("garden"), "Récolte dans 2 h 00")
	_now += 2 * HOUR
	events.show_state(_state)
	assert_string_contains(events.get_card_text("garden"), "Prêt à récolter")
	assert_true(events.has_badge("garden"))
	events.get_card("garden").pressed.emit()
	await wait_process_frames(2)
	assert_true(main.get_garden().visible)
	main.get_garden().back_requested.emit()
	await wait_process_frames(2)
	assert_true(events.visible)
	assert_false(main.get_garden().visible)


## #718: each seed grows its own plant; the beds and the chips fit the screen.
func test_each_seed_shows_its_own_plant() -> void:
	_plant(0, "sun_bulb")
	_plant(1, "mist_lily")
	var first := _screen.get_plot(0).get_picture().texture.resource_path
	assert_string_contains(first, "plant_sun_bulb_1")
	assert_string_contains(_screen.get_plot(1).get_picture().texture.resource_path, "plant_mist_lily_1")
	assert_string_contains(_screen.get_plot(3).get_picture().texture.resource_path, "brambles")
	assert_null(_screen.get_plot(2).get_picture().texture)
	await wait_process_frames(2)
	var area := Rect2(0, 0, 360, 640)
	for plot in _screen.get_plots():
		assert_true(area.encloses(plot.get_global_rect()), str(plot.index))
		assert_gte(plot.size.y, 44.0)
