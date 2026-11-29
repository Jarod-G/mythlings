extends GutTest
## E4-6: bench monsters bring back XP, gold and essences, from the elapsed time, capped.

const NOW := 1796083200
const HOUR := 3600
## ember_fox (flame), tide_sprite (tide) and granite_ram (rock) stay on the bench.
const BENCH := ["ember_fox", "granite_ram", "tide_sprite"]

var expeditions: Expeditions
var catalog: MonsterCatalog


func before_all() -> void:
	var loader := DataLoader.new()
	expeditions = Expeditions.load_from(loader)
	catalog = MonsterCatalog.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())


## A state owning BENCH plus `team`, last collected at NOW.
func _state(team: Array = [], bench: Array = BENCH) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	var col := 0
	for id: String in bench + team:
		data["monsters"][id] = {"level": 1, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	for id: String in team:
		data["team"].append({"monster_id": id, "row": 0, "col": col})
		col += 1
	var state := PlayerState.from_dict(data)
	assert_not_null(state)
	return state


func test_only_bench_monsters_go() -> void:
	var state := _state(["storm_hare"])
	assert_eq(Array(expeditions.bench(state)), BENCH)
	var gains := expeditions.pending(state, catalog, NOW + 8 * HOUR)
	assert_false(gains["xp"].has("storm_hare"))
	assert_eq(gains["essences"].get("storm", 0), 0)


func test_a_full_night_gives_the_decided_gains() -> void:
	var gains := expeditions.pending(_state(), catalog, NOW + 8 * HOUR)
	assert_eq(gains["seconds"], 8 * HOUR)
	assert_eq(gains["xp"], {"ember_fox": 160, "granite_ram": 160, "tide_sprite": 160})
	assert_eq(gains["gold"], 240)
	assert_eq(gains["essences"], {"flame": 4, "rock": 4, "tide": 4})


func test_essences_of_the_same_element_add_up() -> void:
	var gains := expeditions.pending(_state([], ["ember_fox", "ember_fox_twin"]), catalog, NOW + 4 * HOUR)
	assert_eq(gains["essences"], {"flame": 2}, "an id unknown to the data brings no essence")
	assert_eq(gains["xp"]["ember_fox_twin"], 80)


func test_gains_stop_at_the_cap() -> void:
	var gains := expeditions.pending(_state(), catalog, NOW + 100 * HOUR)
	assert_eq(gains, expeditions.pending(_state(), catalog, NOW + 8 * HOUR))


func test_whole_units_are_rounded_down() -> void:
	var gains := expeditions.pending(_state(), catalog, NOW + 3 * HOUR + 59 * 60)
	assert_eq(gains["xp"]["ember_fox"], 79)
	assert_eq(gains["gold"], 117)
	assert_eq(gains["essences"], {"flame": 1, "rock": 1, "tide": 1})


func test_collecting_credits_the_state_once() -> void:
	var state := _state(["storm_hare"])
	var now := NOW + 8 * HOUR
	var gains := expeditions.collect(state, catalog, now)
	assert_eq(gains["gold"], 240)
	assert_eq(state.get_currency("gold"), 240)
	assert_eq(state.get_essence("flame"), 4)
	assert_eq(state.get_monster("ember_fox")["xp"], 160)
	assert_eq(state.get_monster("storm_hare")["xp"], 0)
	assert_eq(state.get_expeditions_last_collected_at(), now)
	assert_eq(state.get_storyteller_xp(), 0)
	assert_true(Expeditions.is_nothing(expeditions.collect(state, catalog, now)))
	assert_eq(state.get_currency("gold"), 240)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_a_clock_set_back_gives_nothing_and_changes_nothing() -> void:
	var state := _state()
	var before := state.to_dict()
	var gains := expeditions.collect(state, catalog, NOW - 5 * HOUR)
	assert_true(Expeditions.is_nothing(gains))
	assert_eq(gains["seconds"], 0)
	assert_eq(state.to_dict(), before)


func test_a_clock_set_back_after_collecting_never_doubles() -> void:
	var state := _state()
	expeditions.collect(state, catalog, NOW + 8 * HOUR)
	expeditions.collect(state, catalog, NOW + 2 * HOUR)
	assert_eq(state.get_expeditions_last_collected_at(), NOW + 8 * HOUR)
	expeditions.collect(state, catalog, NOW + 8 * HOUR)
	assert_eq(state.get_currency("gold"), 240)


func test_too_short_an_absence_keeps_the_clock_running() -> void:
	var state := _state()
	expeditions.collect(state, catalog, NOW + 60)
	assert_eq(state.get_expeditions_last_collected_at(), NOW)


func test_an_empty_bench_still_moves_the_clock() -> void:
	# Otherwise a monster sent to the bench later would be paid for hours it never spent there.
	var state := _state(["storm_hare"], [])
	var gains := expeditions.collect(state, catalog, NOW + 8 * HOUR)
	assert_true(Expeditions.is_nothing(gains))
	assert_eq(state.get_expeditions_last_collected_at(), NOW + 8 * HOUR)


func test_values_come_from_data() -> void:
	var custom := Expeditions.new(DataLoader.new(), {
		"expedition_max_hours": {"value": 2.0},
		"expedition_xp_per_monster_hour": {"value": 100.0},
		"expedition_gold_per_monster_hour": {"value": 1.0},
		"expedition_essence_hours_per_unit": {"value": 0.5},
	})
	var gains := custom.pending(_state(), catalog, NOW + 9 * HOUR)
	assert_eq(gains["xp"]["ember_fox"], 200)
	assert_eq(gains["gold"], 6)
	assert_eq(gains["essences"]["tide"], 4)


func test_missing_values_are_errors() -> void:
	var loader := DataLoader.new()
	Expeditions.new(loader, {})
	assert_eq(loader.errors.size(), 4)
