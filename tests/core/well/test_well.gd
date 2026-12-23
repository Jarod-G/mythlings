extends GutTest
## E5-3: the Well of Oblivion. 50 floors from data, a Guardian and a reward every 10 floors, open
## at Storyteller Rank 5, one reference winning team per floor.

const NOW := 1796083200
const SOLUTIONS := "res://tests/fixtures/well/solutions.json"

var loader: DataLoader
var well: Well


func before_all() -> void:
	loader = DataLoader.new()
	well = Well.load_from(loader)


## A rank `rank` player at floor `floor_number` owning the team of `units` at their level.
func _state(units: Array, rank := 5, floor_number := 0) -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	data["well"]["floor"] = floor_number
	for unit: Dictionary in units:
		data["monsters"][unit["monster_id"]] = {"level": int(unit["level"]), "stars": 0,
				"relics": [null, null], "talents": [null, null, null], "obtained_at": NOW}
	return PlayerState.from_dict(data)


func _solution(floor_number: int) -> Array:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOLUTIONS))
	return all["floor_%02d" % floor_number]


## The saved-team format (C3) of a solution.
func _team(units: Array) -> Array:
	return units.map(func(unit: Dictionary) -> Dictionary:
		return {"monster_id": unit["monster_id"], "row": int(unit["row"]), "col": int(unit["col"])})


# --- data --------------------------------------------------------------------------

func test_the_data_holds_fifty_floors() -> void:
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(well.floor_count(), 50)
	for number in range(1, 51):
		var data := well.get_floor(number)
		assert_between(data["enemies"].size(), 1, 5, str(number))
	assert_eq(well.get_floor(51), {})


func test_a_guardian_and_a_reward_every_ten_floors() -> void:
	var catalog := MonsterCatalog.load_from(loader)
	for number in range(1, 51):
		var data := well.get_floor(number)
		var guardian := number % 10 == 0
		assert_eq(data["guardian"], guardian, str(number))
		assert_eq(data["gold"] > 0 and data["mist_shards"] > 0, guardian, str(number))
		assert_eq(data["capture"] != "", guardian, str(number))
		if guardian:
			assert_eq(catalog.get_def(data["capture"]).rarity, "legendary")
			assert_has(data["enemies"].map(func(e: Dictionary) -> String: return e["monster_id"]),
					data["capture"], str(number))


func test_bad_rows_are_reported_and_end_the_tower() -> void:
	var good := {"id": "floor_01", "floor": 1, "enemy_level": 1, "enemies": "ember_fox:0:0",
			"gold": 0, "mist_shards": 0, "capture": ""}
	var bad := {
		"gap": {"floor": 2},
		"unknown enemy": {"enemies": "nobody:0:0"},
		"level 0": {"enemy_level": 0},
		"capture outside a guardian": {"capture": "ember_fox"},
	}
	for reason: String in bad:
		var errors := DataLoader.new()
		var tables := {}
		for table: String in CombatEngine.TABLES + Well.OWN_TABLES:
			tables[table] = errors.load_table(table)
		var row := good.duplicate()
		row.merge(bad[reason], true)
		tables["well_floors"] = {"floor_01": row}
		assert_eq(Well.new(errors, tables).floor_count(), 0, reason)
		assert_gt(errors.errors.size(), 0, reason)


func test_each_floor_is_won_by_its_reference_team() -> void:
	for number in range(1, 51):
		var units := _solution(number)
		var state := _state(units, 5, number - 1)
		var result := well.fight(state, _team(units), Rng.new(1), NOW)
		assert_eq(result["errors"], PackedStringArray(), str(number))
		assert_true(result["won"], "floor %d" % number)
		assert_eq(state.get_well_floor(), number)


# --- rules -------------------------------------------------------------------------

func test_the_well_opens_at_rank_five() -> void:
	var units := _solution(1)
	var state := _state(units, 4)
	assert_false(well.is_open(state))
	var before := state.to_dict()
	assert_gt(well.fight(state, _team(units), Rng.new(1), NOW)["errors"].size(), 0)
	assert_eq(state.to_dict(), before)
	assert_true(well.is_open(_state(units, 5)))


func test_the_next_floor_is_fought_until_the_top() -> void:
	var state := _state(_solution(1), 5, 7)
	assert_eq(well.next_floor(state), 8)
	state = _state(_solution(1), 5, 50)
	assert_eq(well.next_floor(state), 0)
	assert_gt(well.fight(state, _team(_solution(1)), Rng.new(1), NOW)["errors"].size(), 0)


func test_a_team_needs_five_owned_monsters_on_five_cells() -> void:
	var units := _solution(1)
	var state := _state(units)
	var team := _team(units)
	var unowned := team.duplicate(true)
	unowned[0]["monster_id"] = "nobody"
	var stacked := team.duplicate(true)
	stacked[1]["row"] = stacked[0]["row"]
	stacked[1]["col"] = stacked[0]["col"]
	var before := state.to_dict()
	for bad: Array in [team.slice(0, 4), unowned, stacked]:
		assert_gt(well.fight(state, bad, Rng.new(1), NOW)["errors"].size(), 0)
	assert_eq(state.to_dict(), before)


func test_the_same_placement_always_gives_the_same_fight() -> void:
	var units := _solution(12)
	var first := well.fight(_state(units, 5, 11), _team(units), Rng.new(1), NOW)
	var second := well.fight(_state(units, 5, 11), _team(units), Rng.new(99), NOW)
	assert_eq(second["log"], first["log"])


func test_a_defeat_changes_nothing() -> void:
	var units := _solution(1)
	var state := _state(units, 5, 49)
	var before := state.to_dict()
	var result := well.fight(state, _team(units), Rng.new(1), NOW)
	assert_eq(result["errors"], PackedStringArray())
	assert_false(result["won"])
	var after := state.to_dict()
	# Only the friendship grows on a defeat (#860).
	for key: String in ["friendship", "updated_at"]:
		after.erase(key)
		before.erase(key)
	assert_eq(after, before)


func test_a_guardian_floor_pays_its_reward_and_rolls_its_legendary() -> void:
	var units := _solution(10)
	var state := _state(units, 5, 9)
	watch_signals(state)
	var result := well.fight(state, _team(units), Rng.new(1), NOW + 3)
	assert_signal_emit_count(state, "changed", 1)
	var data := well.get_floor(10)
	assert_eq([result["gold"], result["mist_shards"]], [data["gold"], data["mist_shards"]])
	assert_eq(state.get_currency("gold"), data["gold"])
	assert_eq(state.get_currency("mist_shards"), data["mist_shards"])
	assert_eq(result["capture"]["monster_id"], data["capture"])
	assert_eq(state.get_updated_at(), NOW + 3)
	assert_eq(PlayerState.validate(state.to_dict()), PackedStringArray())


func test_floors_are_cleared_in_order_only() -> void:
	var state := _state([])
	var before := state.to_dict()
	assert_false(state.clear_well_floor(2, 0, 0, NOW))
	assert_false(state.clear_well_floor(1, -1, 0, NOW))
	assert_eq(state.to_dict(), before)
	assert_true(state.clear_well_floor(1, 0, 0, NOW))
	assert_false(state.clear_well_floor(1, 0, 0, NOW))


# --- leaderboard -------------------------------------------------------------------

func test_a_won_floor_gives_its_c4_submission() -> void:
	var units := _solution(12)
	var state := _state(units, 5, 11)
	var result := well.fight(state, _team(units), Rng.new(1), NOW)
	var submission: Dictionary = result["submission"]
	assert_eq(submission["mode"], "well")
	assert_eq(submission["period"], "all")
	assert_eq(submission["score"], 12)
	assert_eq(submission["seed"], 12)
	assert_eq(submission["attempts"], 1)
	assert_eq(submission["team"], result["input"]["teams"]["player"])
	assert_eq(submission["team_power"],
			TeamPower.new(DataLoader.new(), _power_tables()).of(state, _team(units)))


func test_a_defeat_gives_no_submission() -> void:
	var units := _solution(1)
	var state := _state(units, 5, 49)
	var result := well.fight(state, _team(units), Rng.new(1), NOW)
	assert_false(result["won"])
	assert_eq(result["submission"], {})


func test_the_best_floor_can_be_sent_with_the_saved_team() -> void:
	var units := _solution(1)
	var state := _state(units, 5, 8)
	assert_eq(well.best_floor_submission(state), {}, "no saved team")
	state.set_team(_team(units), NOW)
	var submission := well.best_floor_submission(state)
	assert_eq(submission["score"], 8)
	assert_eq(submission["team"].size(), 5)
	assert_gt(submission["team_power"], 0)
	var fresh := _state(units, 5, 0)
	fresh.set_team(_team(units), NOW)
	assert_eq(well.best_floor_submission(fresh), {}, "no floor cleared")


func _power_tables() -> Dictionary:
	var tables := {}
	for table: String in CombatEngine.TABLES:
		tables[table] = loader.load_table(table)
	return tables
