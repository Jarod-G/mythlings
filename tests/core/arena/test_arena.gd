extends GutTest
## E6-41: the Arena's grades, preview, defense upload and fight.

const NOW := 1796083200
const TEAM := [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
		["moss_toad", 1, 0], ["tupilaq", 1, 1]]
const MIGRATION := "res://server/supabase/migrations/20261211180000_arena.sql"

var loader: DataLoader
var arena: Arena


func before_all() -> void:
	loader = DataLoader.new()
	arena = Arena.load_from(loader)


func _state() -> PlayerState:
	var data := PlayerState.new_game(NOW).to_dict()
	for unit: Array in TEAM:
		data["monsters"][unit[0]] = {"level": 20, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	return PlayerState.from_dict(data)


func _team() -> Array:
	return TEAM.map(func(u: Array) -> Dictionary:
		return {"monster_id": u[0], "row": u[1], "col": u[2]})


func _offer() -> Dictionary:
	var units := arena.units_of(_state(), _team())
	return {"defense": JSON.parse_string(JSON.stringify(units)), "storyteller": {}}


## The server's `config` rows of the migration, by key.
func _server_config(key: String) -> Variant:
	var sql := FileAccess.get_file_as_string(MIGRATION)
	var start := sql.find("('%s', '" % key) + key.length() + 6
	return JSON.parse_string(sql.substr(start, sql.find("')", start) - start))


func test_the_data_loads() -> void:
	assert_eq(loader.errors, PackedStringArray())


func test_grades_and_season_rewards() -> void:
	assert_eq(arena.grade_of(0), "bronze")
	assert_eq(arena.grade_of(1099), "bronze")
	assert_eq(arena.grade_of(1100), "silver")
	assert_eq(arena.grade_of(2400), "mythic")
	assert_eq(arena.season_reward("gold"), 70)
	assert_eq(arena.season_reward("unknown"), 0)


func test_the_data_matches_the_server() -> void:
	var settings: Dictionary = _server_config("arena")
	assert_eq(int(settings["start_rating"]), arena.start_rating())
	assert_eq(int(settings["fights_per_day"]), arena.fights_per_day())
	assert_eq(int(settings["k"]), loader.load_table("arena")["elo_k"]["value"])
	var server: Array = _server_config("arena_grades")
	var grades := arena.grades()
	assert_eq(server.size(), grades.size())
	for i in server.size():
		for key: String in ["min_rating", "reset_rating"]:
			assert_eq(int(server[i][key]), grades[i][key], "%s %s" % [server[i]["id"], key])
		assert_eq(server[i]["id"], grades[i]["id"])


func test_preview_is_elo() -> void:
	assert_eq(arena.preview(1000, 1000), {"win": 12, "loss": -12})
	assert_eq(arena.preview(1000, 1200), {"win": 18, "loss": -6})


func test_defense_upload_needs_five_owned_monsters() -> void:
	var state := _state()
	state.set_arena_defense([], NOW)
	assert_eq(arena.defense_upload(state), {})
	assert_eq(state.set_arena_defense(_team(), NOW), PackedStringArray())
	var upload := arena.defense_upload(state)
	assert_eq(upload["defense"].size(), 5)
	assert_eq(upload["defense"][0]["level"], 20)
	assert_gt(upload["team_power"], 0)


func test_a_fight_is_the_same_for_the_same_seed() -> void:
	var first := arena.fight(_state(), _team(), _offer(), 42, NOW)
	assert_eq(first["errors"], PackedStringArray())
	var second := arena.fight(_state(), _team(), _offer(), 42, NOW)
	assert_eq(first["digest"], second["digest"])
	assert_eq(first["digest"].length(), 64)
	assert_eq(first["won"], first["log"]["events"][-1]["winner"] == "player")


func test_the_owner_bonus_goes_to_the_enemy_side() -> void:
	var offer := _offer()
	offer["storyteller"] = {"main": {"atk": 70.0}}
	var result := arena.fight(_state(), _team(), offer, 7, NOW)
	assert_eq(result["errors"], PackedStringArray())
	assert_eq(result["input"]["storyteller"], {"enemy": {"main": {"atk": 70}}})


func test_no_fight_without_a_team_or_a_defense() -> void:
	assert_false(arena.fight(_state(), [], _offer(), 1, NOW)["errors"].is_empty())
	assert_false(arena.fight(_state(), _team(), {}, 1, NOW)["errors"].is_empty())


func test_pay_credits_the_shards() -> void:
	var state := _state()
	arena.pay(state, 2, NOW)
	arena.pay(state, 0, NOW)
	assert_eq(state.get_currency("mist_shards"), 2)


func test_next_grade_and_days_left() -> void:
	var arena := Arena.load_from(DataLoader.new())
	assert_eq(arena.next_grade(1342)["id"], "platinum")
	assert_eq(arena.next_grade(1900), {})
	# 2026-12-23 12:00 UTC, then 2026-02-28.
	assert_eq(Arena.days_left(Time.get_unix_time_from_datetime_string("2026-12-23T12:00:00")), 9)
	assert_eq(Arena.days_left(Time.get_unix_time_from_datetime_string("2026-02-28T12:00:00")), 1)
