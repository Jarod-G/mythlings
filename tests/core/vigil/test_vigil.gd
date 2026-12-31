extends GutTest
## La Veillée (#1039).

const NOW := 1800000000
const DAY := "2027-01-15"
const TEAM := ["ember_fox", "granite_ram", "reef_hippocamp", "moss_toad", "tupilaq"]

var loader: DataLoader
var vigil: Vigil


func before_each() -> void:
	loader = DataLoader.new()
	vigil = Vigil.load_from(loader)


func _state(level := 20) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = JSON.parse_string(JSON.stringify(_monster(level)))
	data["campaign"]["stars"] = {}
	for i in 10:
		data["campaign"]["stars"]["dunes_%02d" % (i + 1)] = 3
	var state := PlayerState.from_dict(data)
	assert_not_null(state, str(PlayerState.validate(PlayerState.migrate(data))))
	return state


func _monster(level: int) -> Dictionary:
	var owned := PlayerState.new_game(NOW)
	owned.grant_starter_team([{"monster_id": "ember_fox", "row": 0, "col": 0}], NOW)
	var monster := owned.get_monster("ember_fox")
	monster["level"] = level
	return monster


func _team() -> Array:
	var team := []
	for i in TEAM.size():
		team.append({"monster_id": TEAM[i], "row": i / 3, "col": i % 3})
	return team


func _started(level := 20, run_seed := 7) -> PlayerState:
	var state := _state(level)
	assert_eq(vigil.start(state, _team(), run_seed, NOW), PackedStringArray())
	return state


func test_data_has_18_valid_powers() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var kinds := {}
	for id in vigil.power_ids():
		var kind: String = vigil.power(id)["kind"]
		kinds[kind] = kinds.get(kind, 0) + 1
	assert_eq(kinds, {"simple": 8, "rule": 6, "team": 4})


func test_opens_after_dunes_10() -> void:
	var state := PlayerState.new_game(NOW)
	assert_false(vigil.is_open(state))
	state.record_level_stars("dunes_10", 1, NOW)
	assert_true(vigil.is_open(state))


func test_eight_foes_end_with_a_guardian_and_follow_the_seed() -> void:
	var run := vigil.run(_started())
	assert_eq(run["foes"].size(), 8)
	assert_true(run["foes"][7] in ["dunes_10", "dunes_20"])
	assert_eq(vigil.run(_started())["foes"], run["foes"])
	assert_ne(vigil.run(_started(20, 8))["foes"], run["foes"])


func test_same_seed_and_choices_give_the_same_run() -> void:
	var first := _play(_started(40))
	var second := _play(_started(40))
	assert_eq(first, second)


## Plays a run to its end, taking the first power offered: [logs and offers].
func _play(state: PlayerState) -> Array:
	var seen := []
	while not vigil.run(state).is_empty():
		var offer: Array = vigil.run(state)["offer"]
		if not offer.is_empty():
			seen.append(offer)
			assert_true(vigil.choose(state, offer[0], NOW))
			continue
		var result := vigil.fight(state, DAY, NOW)
		assert_eq(result["errors"], PackedStringArray())
		assert_eq(CombatLogValidator.new().validate_log(result["log"], result["input"], 60.0),
				PackedStringArray())
		seen.append(result["log"])
	return seen


func test_offer_has_three_distinct_powers_and_waits_for_a_choice() -> void:
	var state := _started(40)
	assert_true(vigil.fight(state, DAY, NOW)["won"])
	var offer: Array = vigil.run(state)["offer"]
	assert_eq(offer.size(), 3)
	assert_eq(_unique(offer).size(), 3)
	assert_false(vigil.fight(state, DAY, NOW)["errors"].is_empty())
	assert_false(vigil.choose(state, "unknown", NOW))
	assert_true(vigil.choose(state, offer[1], NOW))
	assert_eq(vigil.run(state)["powers"], {offer[1]: 1})


func _unique(items: Array) -> Dictionary:
	var seen := {}
	for item: String in items:
		seen[item] = true
	return seen


func test_team_power_only_for_its_team_and_a_power_twice_at_most() -> void:
	var run := vigil.run(_started())
	for fight in 200:
		run["fight"] = fight
		var offer := vigil._draw_offer(run)
		assert_false("all_burns" in offer, "one flame only")
	for id in vigil.power_ids():
		run["powers"][id] = 2
	run["powers"]["sharp_claws"] = 1
	assert_eq(vigil._draw_offer(run), ["sharp_claws"])


func test_health_carries_over() -> void:
	var state := _started(40)
	var result := vigil.fight(state, DAY, NOW)
	assert_true(result["won"])
	var final := {}
	var max_hp := {}
	for event: Dictionary in result["log"]["events"]:
		if event["type"] == "spawn":
			final[event["actor"]["uid"]] = event["hp"]
			max_hp[event["actor"]["uid"]] = event["max_hp"]
		elif event["type"] in ["damage", "heal"]:
			final[event["targets"][0]["uid"]] = event["hp"]
	var health: Dictionary = vigil.run(state)["health"]
	for i in TEAM.size():
		var uid := "p%d" % i
		var expected := 300
		if final[uid] > 0:
			expected = mini(1000, final[uid] * 1000 / max_hp[uid] + 250)
		assert_eq(int(health[TEAM[i]]), expected, TEAM[i])


func test_rewards_are_kept_and_a_defeat_ends_the_run() -> void:
	var state := _started(20)
	var saved := state.get_vigil()
	saved["run"]["level"] = 60
	state.set_vigil(saved, NOW)
	var result := vigil.fight(state, DAY, NOW)
	assert_false(result["won"])
	assert_true(result["ended"])
	assert_eq(vigil.run(state), {})
	assert_eq(state.get_currency("gold"), 0)


func test_saved_run_resumes_the_same() -> void:
	var state := _started(40)
	vigil.fight(state, DAY, NOW)
	var reloaded := PlayerState.from_dict(JSON.parse_string(JSON.stringify(state.to_dict())))
	assert_not_null(reloaded)
	for copy: PlayerState in [state, reloaded]:
		vigil.choose(copy, vigil.run(copy)["offer"][0], NOW)
	assert_eq(vigil.fight(reloaded, DAY, NOW)["log"], vigil.fight(state, DAY, NOW)["log"])


func test_first_finished_run_of_the_day_pays_triple() -> void:
	var state := _started(60)
	_make_easy(state)
	_play(state)
	assert_eq(state.get_vigil()["paid_day"], DAY)
	var first := state.get_currency("gold")
	vigil.start(state, _team(), 7, NOW)
	_make_easy(state)
	_play(state)
	assert_eq(first, (state.get_currency("gold") - first) * 3)


func _make_easy(state: PlayerState) -> void:
	var saved := state.get_vigil()
	saved["run"]["level"] = 1
	state.set_vigil(saved, NOW)
