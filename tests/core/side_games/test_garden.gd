extends GutTest
## E17-9: the "Jardin de Brume" (#661).

# 2026-12-07 12:00 UTC, a Monday.
const MONDAY := 1796644800
const HOUR := 3600

var _garden: Garden
var _state: PlayerState


func before_each() -> void:
	var loader := DataLoader.new()
	_garden = Garden.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())
	_state = PlayerState.new_game(MONDAY)
	_state.add_currency("gold", 1000, MONDAY)


func _plot(index: int, now := MONDAY) -> Dictionary:
	return _garden.view(_state, now)[index]


func test_three_plots_open_at_first_the_others_by_rank() -> void:
	var plots := _garden.view(_state, MONDAY)
	assert_eq(plots.map(func(plot: Dictionary) -> bool: return plot["unlocked"]),
			[true, true, true, false, false])
	assert_eq([plots[3]["rank"], plots[4]["rank"]], [20, 35])
	assert_ne(_garden.plant(_state, 3, "sun_bulb", MONDAY), PackedStringArray())
	var data := _state.to_dict()
	data["storyteller"]["rank"] = 20
	_state = PlayerState.new(data)
	assert_eq(_garden.plant(_state, 3, "sun_bulb", MONDAY), PackedStringArray())


func test_planting_pays_the_seed_and_fills_an_empty_plot_only() -> void:
	var gold := _state.get_currency("gold")
	assert_eq(_garden.plant(_state, 1, "sun_bulb", MONDAY), PackedStringArray())
	assert_eq(_state.get_currency("gold"), gold - 50)
	assert_eq(_plot(1)["seed"], "sun_bulb")
	assert_eq(_plot(0)["seed"], "")
	assert_ne(_garden.plant(_state, 1, "sun_bulb", MONDAY), PackedStringArray())
	assert_ne(_garden.plant(_state, 0, "nope", MONDAY), PackedStringArray())
	assert_ne(_garden.plant(_state, 0, "mist_lily", MONDAY), PackedStringArray(), "no cloth")
	assert_eq(_state.get_currency("gold"), gold - 50)


func test_it_grows_in_real_time_and_waits_once_ripe() -> void:
	_garden.plant(_state, 0, "sun_bulb", MONDAY)
	assert_eq(_plot(0, MONDAY + HOUR)["ready_in"], HOUR)
	assert_false(_plot(0, MONDAY + HOUR)["ready"])
	assert_ne(_garden.harvest(_state, 0, MONDAY + HOUR)["errors"], PackedStringArray())
	assert_true(_plot(0, MONDAY + 300 * HOUR)["ready"])
	var gold := _state.get_currency("gold")
	var harvest := _garden.harvest(_state, 0, MONDAY + 300 * HOUR)
	assert_eq(harvest["rewards"], {"gold": 120})
	assert_eq(_state.get_currency("gold"), gold + 120)
	assert_eq(_plot(0)["seed"], "")
	assert_ne(_garden.harvest(_state, 0, MONDAY + 300 * HOUR)["errors"], PackedStringArray())


func test_a_clock_set_back_grows_nothing() -> void:
	_garden.plant(_state, 0, "sun_bulb", MONDAY)
	assert_eq(_plot(0, MONDAY - 10 * HOUR)["ready_in"], 2 * HOUR)
	assert_false(_plot(0, MONDAY - 10 * HOUR)["ready"])


func test_a_saved_garden_survives_a_reload_and_every_seed_has_a_name() -> void:
	_garden.plant(_state, 2, "sun_bulb", MONDAY)
	var reloaded := PlayerState.from_dict(JSON.parse_string(JSON.stringify(_state.to_dict())))
	assert_eq(PlayerState.validate(reloaded.to_dict()), PackedStringArray())
	assert_eq(_garden.view(reloaded, MONDAY)[2]["seed"], "sun_bulb")
	for seed_row: Dictionary in _garden.seeds():
		assert_ne(tr(seed_row["name_key"]), seed_row["name_key"])
