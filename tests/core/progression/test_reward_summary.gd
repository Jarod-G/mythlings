extends GutTest
## E5-11: what a fight gave, read from the state around it and the mode's result.

const NOW := 1796083200
const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
		["moss_toad", 1, 0], ["tupilaq", 1, 1]]

var loader: DataLoader
var rewards: RewardSummary


func before_all() -> void:
	loader = DataLoader.new()
	rewards = RewardSummary.load_from(loader)


func _state(level := 30, rank := 10) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	for unit: Array in TEAM:
		data["monsters"][unit[0]] = {"level": level, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": unit[0], "row": unit[1], "col": unit[2]})
	return PlayerState.from_dict(data)


func _of_kind(entries: Array, kind: String) -> Array:
	return entries.filter(func(e: Dictionary) -> bool: return e["kind"] == kind)


func test_a_campaign_win_lists_every_gain_of_the_core_result() -> void:
	var state := _state()
	var before := PlayerState.from_dict(state.to_dict())
	var result := Campaign.load_from(loader).fight(state, "dunes_01", Rng.new(1), NOW)
	var entries := rewards.of(before, state, result)
	assert_eq(_of_kind(entries, "stars")[0]["value"], result["stars"])
	assert_eq(_of_kind(entries, "currency"), [{"kind": "currency", "id": "gold",
			"amount": result["gold"]}])
	var xp := _of_kind(entries, "xp")
	assert_eq(xp.size(), 5)
	assert_eq([xp[0]["amount"], xp[0]["from"], xp[0]["to"]], [result["xp"], 0, result["xp"]])
	assert_gt(xp[0]["cost"], 0)
	assert_eq(_of_kind(entries, "storyteller")[0]["amount"], result["xp"] * 5)
	var shown := _of_kind(entries, "capture") + _of_kind(entries, "thread")
	assert_eq(shown.size(), result["captures"].size())


func test_a_monster_with_enough_xp_is_ready_to_level_up_and_a_rank_is_counted() -> void:
	var state := _state(1, 1)
	var before := PlayerState.from_dict(state.to_dict())
	state.grant_win_xp({"ember_fox": 100000}, Leveling.load_from(loader), NOW)
	var entries := rewards.of(before, state, {})
	assert_true(_of_kind(entries, "xp")[0]["ready"])
	var storyteller: Dictionary = _of_kind(entries, "storyteller")[0]
	assert_eq(storyteller["amount"], 100000)
	assert_gt(storyteller["rank_up"], 0)
	assert_eq(storyteller["rank"], state.get_storyteller_rank())


func test_captures_show_new_duplicates_and_the_thread() -> void:
	var state := _state()
	var result := {"captures": [
		{"monster_id": "likho_one_eye", "captured": true, "new": true, "fragments": 0, "thread": 0},
		{"monster_id": "ember_fox", "captured": true, "new": false, "fragments": 5, "thread": 0},
		{"monster_id": "moss_toad", "captured": false, "new": false, "fragments": 0, "thread": 7},
		{}]}
	var entries := rewards.of(state, state, result)
	assert_eq(_of_kind(entries, "capture").map(func(e: Dictionary) -> Array:
		return [e["monster_id"], e["new"], e["fragments"]]),
			[["likho_one_eye", true, 0], ["ember_fox", false, 5]])
	var thread: Dictionary = _of_kind(entries, "thread")[0]
	assert_eq([thread["thread"], thread["guaranteed_at"]], [7, 30])


func test_a_well_win_shows_its_floor_and_guardian_rewards() -> void:
	var state := _state(60)
	var before := PlayerState.from_dict(state.to_dict())
	var result := {"won": true, "floor": 10, "capture": {}}
	state.clear_well_floor(1, 100, 3, NOW)
	var entries := rewards.of(before, state, result)
	assert_eq(_of_kind(entries, "floor")[0]["value"], 10)
	assert_eq(_of_kind(entries, "currency").map(
			func(e: Dictionary) -> Array: return [e["id"], e["amount"]]),
			[["gold", 100], ["mist_shards", 3]])


func test_echo_and_titan_show_score_best_tier_and_essences() -> void:
	var state := _state()
	var before := PlayerState.from_dict(state.to_dict())
	var echo := Echo.load_from(loader).fight(state, state.get_team(), NOW)
	var entries := rewards.of(before, state, echo)
	assert_eq(_of_kind(entries, "score"), [{"kind": "score", "value": echo["score"],
			"best": echo["score"]}])
	assert_eq(_of_kind(entries, "essence"), [{"kind": "essence", "element": echo["element"],
			"amount": echo["essences"]}])
	var data := state.to_dict()
	for id in Campaign.load_from(loader).region_level_ids("amber_dunes"):
		data["campaign"]["stars"][id] = 1
	state = PlayerState.from_dict(data)
	before = PlayerState.from_dict(state.to_dict())
	var titan := Titan.load_from(loader).fight(state, state.get_team(), NOW)
	entries = rewards.of(before, state, titan)
	assert_eq(_of_kind(entries, "score")[0]["best"], titan["score"])
	assert_eq(_of_kind(entries, "tier")[0]["value"], state.get_titan()["tier"])


func test_a_defeat_lists_nothing() -> void:
	var state := _state()
	assert_eq(rewards.of(state, state, {"stars": 0, "captures": []}), [])
	assert_eq(rewards.of(state, state, {"won": false, "floor": 3, "capture": {}}), [])
