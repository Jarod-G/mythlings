extends GutTest
## E16-7: where Cloth and Mist Thread come from.

const NOW := 1796083200
const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]


func _state(level := 60) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in TEAM.size():
		data["monsters"][TEAM[i]] = {"level": level, "stars": 5, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		data["team"].append({"monster_id": TEAM[i], "row": floori(i / 3.0), "col": i % 3})
	return PlayerState.from_dict(data)


func test_campaign_gives_cloth_more_on_the_first_win() -> void:
	var campaign := Campaign.load_from(DataLoader.new())
	var state := _state()
	campaign.fight(state, "dunes_01", Rng.new(1), NOW)
	assert_eq(state.get_currency("cloth"), 3)
	campaign.fight(state, "dunes_01", Rng.new(2), NOW)
	assert_eq(state.get_currency("cloth"), 4)
	campaign.sweep(state, "dunes_01", "2026-11-28", Rng.new(3), NOW)
	assert_eq(state.get_currency("cloth"), 5)


func test_well_floors_give_mist_thread() -> void:
	var well := Well.load_from(DataLoader.new())
	var state := _state()
	var data := state.to_dict()
	data["storyteller"]["rank"] = 10
	state = PlayerState.from_dict(data)
	well.fight(state, state.get_team(), Rng.new(1), NOW)
	assert_eq(state.get_currency("mist_thread"), 1)


func test_expeditions_give_cloth_with_the_hours_away() -> void:
	var expeditions := Expeditions.load_from(DataLoader.new())
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	var data := _state().to_dict()
	data["monsters"]["moss_toad"] = data["monsters"]["ember_fox"].duplicate(true)
	var state := PlayerState.from_dict(data)
	var gains := expeditions.collect(state, catalog, NOW + 8 * 3600)
	assert_eq(gains["cloth"], 4)
	assert_eq(state.get_currency("cloth"), 4)
	assert_false(Expeditions.is_nothing(gains))


func test_a_claimed_quest_and_a_titan_rank_pay_materials() -> void:
	var dailies := Dailies.load_from(DataLoader.new())
	assert_eq(dailies.cloth_per_quest(), 1)
	var titan := Titan.load_from(DataLoader.new())
	assert_eq(titan.rank_reward(400, 1000)["mist_thread"], 5)
	var state := _state()
	assert_true(state.claim_titan_rank("2026-W47", 1, 1, NOW, false, 5))
	assert_eq(state.get_currency("mist_thread"), 5)
