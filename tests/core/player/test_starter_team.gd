extends GutTest
## E5-7: the five commons a new player starts with (decision on #140), from data.

const NOW := 1796083200

var loader: DataLoader
var starter: StarterTeam


func before_each() -> void:
	loader = DataLoader.new()
	starter = StarterTeam.load_from(loader)


func test_a_new_player_gets_the_five_commons_as_a_team() -> void:
	var state := PlayerState.new_game(NOW)
	watch_signals(state)
	assert_true(starter.grant(state, NOW + 1))
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(Array(state.get_monster_ids()),
			["ember_fox", "granite_ram", "moss_toad", "reef_hippocamp", "tupilaq"])
	assert_eq(state.get_monster("tupilaq")["level"], 1)
	assert_eq(state.get_team().size(), 5)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())
	assert_eq(state.get_updated_at(), NOW + 1)
	assert_signal_emit_count(state, "changed", 1)


func test_the_starter_team_can_fight_the_first_level() -> void:
	var state := PlayerState.new_game(NOW)
	starter.grant(state, NOW)
	var campaign := Campaign.load_from(loader)
	var result := campaign.fight(state, "dunes_01", Rng.new(1), NOW)
	assert_eq(result["errors"], PackedStringArray())
	assert_gt(result["stars"], 0)


func test_it_is_granted_once() -> void:
	var state := PlayerState.new_game(NOW)
	starter.grant(state, NOW)
	var before := state.to_dict()
	assert_false(starter.grant(state, NOW + 1))
	assert_eq(state.to_dict(), before)


func test_bad_data_grants_nothing() -> void:
	var catalog := MonsterCatalog.load_from(loader)
	for table: Dictionary in [{}, {"nobody": {"id": "nobody", "row": 0, "col": 0}},
			{"ember_fox": {"id": "ember_fox", "row": 2, "col": 0}}]:
		var errors := DataLoader.new()
		var broken := StarterTeam.new(errors, table, catalog)
		assert_false(broken.grant(PlayerState.new_game(NOW), NOW))
		assert_gt(errors.errors.size(), 0)
