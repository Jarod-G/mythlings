extends GutTest
## E5-5: 5 daily quests drawn for variety, their progress and rewards, from Storyteller Rank 3.

const NOW := 1796083200
## The game day of NOW.
var DAY := GameDay.of(NOW)
var NEXT := GameDay.of(NOW + 86400)
const OWNED := ["ember_fox", "granite_ram", "reef_hippocamp", "moss_toad", "tupilaq"]

var loader: DataLoader
var dailies: Dailies


func before_all() -> void:
	loader = DataLoader.new()
	dailies = Dailies.load_from(loader)


func _state(rank := 3) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	for id: String in OWNED:
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	return PlayerState.from_dict(data)


func _with_quests(ids: Array) -> PlayerState:
	var state := _state()
	assert_true(state.set_daily_quests(DAY, PackedStringArray(ids), NOW))
	return state


## A fight with `team`, won or lost, with `ultimates` player ultimates and `ko` player KO.
func _fight(state: PlayerState, team: Array, won := true, ultimates := 0, ko := 0) -> void:
	var player := team.map(func(id: String) -> Dictionary: return {"monster_id": id})
	var events := []
	for i in ultimates:
		events.append({"type": "ultimate", "actor": {"side": "player"}})
	events.append({"type": "ultimate", "actor": {"side": "enemy"}})
	for i in ko:
		events.append({"type": "death", "actor": {"side": "player"}})
	events.append({"type": "end", "winner": "player" if won else "enemy"})
	dailies.record_fight(state, {"teams": {"player": player}}, {"events": events}, NOW)


func _progress(state: PlayerState) -> Dictionary:
	var result := {}
	for quest: Dictionary in state.get_dailies()["quests"]:
		result[quest["id"]] = quest["progress"]
	return result


# --- draw ------------------------------------------------------------------------------

func test_five_different_quests_are_drawn_once_a_day() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var state := _state()
	watch_signals(state)
	assert_true(dailies.refresh(state, DAY, Rng.new(1), NOW))
	var ids := _progress(state).keys()
	assert_eq(ids.size(), 5)
	assert_false(dailies.refresh(state, DAY, Rng.new(2), NOW))
	assert_false(dailies.refresh(state, GameDay.of(NOW - 86400), Rng.new(2), NOW), "clock set back")
	assert_eq(_progress(state).keys(), ids)
	assert_signal_emit_count(state, "changed", 1)
	assert_true(dailies.refresh(state, NEXT, Rng.new(2), NOW))
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_a_draw_is_varied_playable_and_seeded() -> void:
	for seed_value in 40:
		var state := _state()
		dailies.refresh(state, DAY, Rng.new(seed_value), NOW)
		var kinds := {}
		for id: String in _progress(state):
			var quest := dailies.quest(id)
			kinds[quest["kind"]] = kinds.get(quest["kind"], 0) + 1
			if quest["target"] != "":
				assert_true(quest["target"] in ["flame", "rock", "tide", "sylve", "frost",
						"blade", "guardian", "binder"], "%s not playable" % id)
		for kind: String in kinds:
			assert_lte(kinds[kind], 2, "seed %d: %s" % [seed_value, kind])
		var again := _state()
		dailies.refresh(again, DAY, Rng.new(seed_value), NOW)
		assert_eq(_progress(again), _progress(state))


func test_quests_open_at_rank_three() -> void:
	var state := _state(2)
	assert_false(dailies.is_open(state))
	assert_false(dailies.refresh(state, DAY, Rng.new(1), NOW))
	assert_true(dailies.is_open(_state(3)))


# --- progress and rewards ---------------------------------------------------------------

func test_won_fights_move_the_matching_quests() -> void:
	var state := _with_quests(["win_any", "win_sylve", "win_guardian", "ultimates", "flawless"])
	_fight(state, ["moss_toad", "ember_fox"], true, 3, 0)
	assert_eq(_progress(state), {"win_any": 1, "win_sylve": 1, "win_guardian": 0,
			"ultimates": 3, "flawless": 1})
	_fight(state, ["granite_ram"], true, 0, 1)
	_fight(state, ["moss_toad", "granite_ram"], false, 2, 0)
	assert_eq(_progress(state), {"win_any": 2, "win_sylve": 1, "win_guardian": 1,
			"ultimates": 5, "flawless": 1})


func test_progress_stops_at_the_goal_and_a_quest_is_claimed_once() -> void:
	var state := _with_quests(["win_sylve"])
	var quest := dailies.quest("win_sylve")
	assert_gt(dailies.claim(state, "win_sylve", NOW).size(), 0, "not done")
	for i in quest["goal"] + 2:
		_fight(state, ["moss_toad"])
	assert_eq(_progress(state)["win_sylve"], quest["goal"])
	var xp := state.get_storyteller_xp()
	assert_eq(dailies.claim(state, "win_sylve", NOW), PackedStringArray())
	assert_eq(state.get_currency("scales"), quest["scales"])
	assert_eq(state.get_currency("awakening_shards"), quest["awakening_shards"])
	assert_eq(state.get_storyteller_xp(), xp + quest["xp"])
	var before := state.to_dict()
	assert_gt(dailies.claim(state, "win_sylve", NOW).size(), 0)
	assert_gt(dailies.claim(state, "win_any", NOW).size(), 0, "not drawn")
	assert_eq(state.to_dict(), before)


func test_claim_all_pays_the_sum_of_the_finished_quests_in_one_change() -> void:
	var state := _with_quests(["win_any", "win_sylve", "ultimates"])
	for id: String in ["win_any", "win_sylve"]:
		state.add_quest_progress(id, 100, dailies.quest(id)["goal"], NOW)
	assert_eq(dailies.claimable_ids(state), PackedStringArray(["win_any", "win_sylve"]))
	var xp := state.get_storyteller_xp()
	var expected := {"scales": 0, "awakening_shards": 0, "xp": 0}
	for id: String in ["win_any", "win_sylve"]:
		for reward: String in expected:
			expected[reward] += dailies.quest(id)[reward]
	expected["cloth"] = 2
	watch_signals(state)
	assert_eq(dailies.claim_all(state, NOW), expected)
	assert_signal_emit_count(state, "changed", 1)
	assert_eq(state.get_currency("scales"), expected["scales"])
	assert_eq(state.get_currency("awakening_shards"), expected["awakening_shards"])
	assert_eq(state.get_storyteller_xp(), xp + expected["xp"])
	var before := state.to_dict()
	assert_eq(dailies.claim_all(state, NOW), {}, "nothing left")
	assert_eq(state.to_dict(), before)
	assert_eq(dailies.claimable_ids(state), PackedStringArray())


func test_every_quest_has_its_french_text() -> void:
	var text := FileAccess.get_file_as_string("res://data/i18n/strings.csv")
	for id in dailies.quest_ids():
		assert_string_contains(text, "\nquest.%s.name," % id)
