extends GutTest
## E9-4: seeded genetic search of the best team (monsters, cells, orders) against every Titan and
## affix.

var loader: DataLoader
var search: TeamSearch


func before_each() -> void:
	loader = DataLoader.new()
	search = TeamSearch.load_from(loader)
	search.population = 6
	search.generations = 3
	search.elites = 2


func test_every_titan_and_affix_pair_is_covered() -> void:
	assert_eq(loader.errors, PackedStringArray())
	var combos := search.combos()
	assert_gte(combos.size(), 48)
	var seen := {}
	for combo: Dictionary in combos:
		seen["%s %s" % [combo["titan"], combo["affix"]]] = true
	assert_eq(seen.size(), combos.size())


func test_a_search_returns_a_legal_team_and_its_score() -> void:
	var row := search.best("cinder_titan", "thick_mist", 3)
	assert_eq(search.errors, PackedStringArray())
	assert_eq([row["titan"], row["affix"]], ["cinder_titan", "thick_mist"])
	assert_gt(row["score"], 0)
	var input := search.combat_input(row["team"], "cinder_titan", "thick_mist")
	assert_eq(CombatLogValidator.new().validate_input(input), PackedStringArray())
	var ids := {}
	for unit: Dictionary in row["team"]:
		ids[unit["monster_id"]] = true
	assert_eq(ids.size(), 5)
	assert_eq(search.score(row["team"], "cinder_titan", "thick_mist"), row["score"])


func test_the_same_seed_gives_the_same_report() -> void:
	assert_eq(search.best("titan_tide", "swift_mist", 7), search.best("titan_tide", "swift_mist", 7))


func test_more_generations_never_score_less() -> void:
	search.generations = 1
	var first: int = search.best("titan_rock", "cruel_mist", 5)["score"]
	search.generations = 5
	assert_gte(search.best("titan_rock", "cruel_mist", 5)["score"], first)


func test_an_unknown_pair_is_an_error() -> void:
	assert_eq(search.best("nobody", "thick_mist", 1), {})
	assert_gt(search.errors.size(), 0)
	assert_eq(search.best("cinder_titan", "no_mist", 1), {})


func test_the_report_has_one_line_per_pair_and_the_monster_usage() -> void:
	var rows: Array = [search.best("cinder_titan", "thick_mist", 1),
			search.best("titan_tide", "swift_mist", 1)]
	var lines := TeamSearch.to_csv(rows).strip_edges().split("\n")
	assert_eq(lines.size(), 3)
	assert_eq(lines[0], "titan,affix,score,team")
	var usage := TeamSearch.usage(rows)
	assert_almost_eq(float(usage.values().reduce(
			func(sum: float, share: float) -> float: return sum + share, 0.0)), 5.0, 0.001)
