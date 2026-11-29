extends GutTest
## E5-8: campaign, Well and Echo fights move the day's quests, in the same change as their rewards.

const NOW := 1796083200
const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
		["moss_toad", 1, 0], ["tupilaq", 1, 1]]
const QUESTS := ["win_any", "win_sylve", "ultimates", "flawless"]

var loader: DataLoader
var campaign: Campaign
var well: Well
var echo: Echo


func before_all() -> void:
	loader = DataLoader.new()
	campaign = Campaign.load_from(loader)
	well = Well.load_from(loader)
	echo = Echo.load_from(loader)


## A rank 10 player with a strong team and today's quests drawn on `day`.
func _state(day := GameDay.of(NOW)) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 10
	for unit: Array in TEAM:
		data["monsters"][unit[0]] = {"level": 40, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": unit[0], "row": unit[1], "col": unit[2]})
	var state := PlayerState.from_dict(data)
	assert_true(state.set_daily_quests(day, PackedStringArray(QUESTS), NOW))
	return state


func _progress(state: PlayerState) -> Dictionary:
	var result := {}
	for quest: Dictionary in state.get_dailies()["quests"]:
		result[quest["id"]] = quest["progress"]
	return result


func test_a_campaign_win_moves_the_quests_in_one_change() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var state := _state()
	watch_signals(state)
	campaign.fight(state, "dunes_01", Rng.new(1), NOW)
	assert_eq([_progress(state)["win_any"], _progress(state)["win_sylve"]], [1, 1])
	assert_eq(_progress(state)["flawless"], 1)
	assert_signal_emit_count(state, "changed", 1)


func test_a_sweep_counts_as_a_win_without_ultimates_or_flawless() -> void:
	var state := _state()
	state.record_level_stars("dunes_01", 3, NOW)
	watch_signals(state)
	campaign.sweep(state, "dunes_01", GameDay.of(NOW), Rng.new(1), NOW)
	assert_eq(_progress(state), {"win_any": 1, "win_sylve": 1, "ultimates": 0, "flawless": 0})
	assert_signal_emit_count(state, "changed", 1)


func test_a_well_win_moves_the_quests() -> void:
	var state := _state()
	watch_signals(state)
	var result := well.fight(state, state.get_team(), Rng.new(1), NOW)
	assert_true(result["won"])
	assert_eq(_progress(state)["win_any"], 1)
	assert_signal_emit_count(state, "changed", 1)


func test_an_echo_attempt_counts_its_ultimates() -> void:
	var state := _state()
	watch_signals(state)
	var result := echo.fight(state, state.get_team(), NOW)
	assert_eq(result["errors"], PackedStringArray())
	assert_gt(_progress(state)["ultimates"], 0)
	assert_signal_emit_count(state, "changed", 1)


func test_quests_of_another_day_do_not_move() -> void:
	var state := _state("2026-01-01")
	campaign.fight(state, "dunes_01", Rng.new(1), NOW)
	assert_eq(_progress(state)["win_any"], 0)


func test_nested_batches_emit_once() -> void:
	var state := PlayerState.new_game(NOW)
	watch_signals(state)
	state.batch(func() -> void:
		state.batch(func() -> void: state.add_currency("gold", 1, NOW))
		state.add_currency("gold", 1, NOW))
	assert_signal_emit_count(state, "changed", 1)
	state.add_currency("gold", 1, NOW)
	assert_signal_emit_count(state, "changed", 2)
