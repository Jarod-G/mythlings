extends GutTest
## E12-1: the tutorials read from tutorials.csv and the facts their triggers wait for.

const NOW := 1796083200

var _rules: Tutorials


func before_all() -> void:
	_rules = Tutorials.load_from(DataLoader.new())


func _table(rows: Array) -> Dictionary:
	var table := {}
	for row: Array in rows:
		table[row[0]] = {"id": row[0], "trigger": row[1], "target": row[2],
				"text_key": "ui.tutorial.home", "next": row[3]}
	return table


func test_the_data_loads_without_errors() -> void:
	var loader := DataLoader.new()
	Tutorials.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())


func test_each_chain_starts_where_no_step_leads() -> void:
	assert_eq(_rules.ids(),
			PackedStringArray(["first_session", "first_levelup", "first_chest", "first_quests",
					"team_rows", "first_awakening", "first_relic", "leaderboard", "grimoire", "well", "echo", "titan"]))
	assert_eq(_rules.chain("first_session"), PackedStringArray(["first_session", "first_level",
			"first_placement", "first_fight", "first_result", "first_team"]))
	assert_eq(_rules.chain("well"), PackedStringArray(["well"]))
	assert_eq(_rules.chain("nowhere"), PackedStringArray())


func test_a_step_waits_for_a_screen_and_maybe_a_fact() -> void:
	var rules := Tutorials.new(DataLoader.new(),
			_table([["relic", "home:first_relic", "", ""]]))
	assert_false(rules.matches("relic", "home", PackedStringArray()))
	assert_false(rules.matches("relic", "well", PackedStringArray(["first_relic"])))
	assert_true(rules.matches("relic", "home", PackedStringArray(["first_relic"])))


func test_bad_rows_are_refused() -> void:
	for rows: Array in [[["a", "", "", ""]], [["a", "home", "", "gone"]],
			[["a", "home:first_dragon", "", ""]],
			[["a", "home", "", "b"], ["b", "home", "", "a"]]]:
		var loader := DataLoader.new()
		var rules := Tutorials.new(loader, _table(rows))
		assert_ne(loader.errors.size(), 0, str(rows))
		assert_eq(rules.ids(), PackedStringArray(), str(rows))


func test_the_facts_follow_the_state() -> void:
	var unlocks := UnlockRules.load_from(DataLoader.new())
	assert_eq(Tutorials.facts(PlayerState.new_game(NOW), unlocks, 0), PackedStringArray())
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = 10
	data["fragments"] = {"ember_fox": 3}
	data["monsters"]["ember_fox"] = {"level": 1, "stars": 0,
			"relics": [{"stat": "atk", "plus": 0}, null], "talents": [null, null, null],
			"obtained_at": NOW}
	assert_eq(Tutorials.facts(PlayerState.from_dict(data), unlocks, 1),
			PackedStringArray(["unlocked_quests", "unlocked_well", "unlocked_echo",
			"unlocked_titan", "first_fragment", "first_relic"]))


## E12-6: the team lesson waits for a full team of five.
func test_the_team_lesson_waits_for_five_monsters_in_the_team() -> void:
	var unlocks := UnlockRules.load_from(DataLoader.new())
	var data := PlayerState.new_game(NOW).to_dict()
	var team := []
	for i in 5:
		var id := "m%d" % i
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
		team.append({"monster_id": id, "row": i / 3, "col": i % 3})
	data["team"] = team.slice(0, 4)
	assert_false("team_full" in Tutorials.facts(PlayerState.from_dict(data), unlocks, 0))
	data["team"] = team
	var full := PlayerState.from_dict(data)
	assert_eq(full.get_team().size(), 5, "fixture team accepted")
	assert_true("team_full" in Tutorials.facts(full, unlocks, 0))
	assert_true(_rules.matches("team_rows", "team", PackedStringArray(["team_full"])))
	assert_eq(_rules.chain("team_rows"),
			PackedStringArray(["team_rows", "team_elements", "team_lineages"]))


## E12-4: awakening and relic lessons come on the monster sheet, once their fact holds.
func test_the_awakening_and_relic_lessons_wait_for_the_sheet_and_their_fact() -> void:
	assert_false(_rules.matches("first_awakening", "sheet", PackedStringArray()))
	assert_true(_rules.matches("first_awakening", "sheet", PackedStringArray(["first_fragment"])))
	assert_false(_rules.matches("first_relic", "grimoire", PackedStringArray(["first_relic"])))
	assert_true(_rules.matches("first_relic", "sheet", PackedStringArray(["first_relic"])))


## E12-5: the leaderboard explains itself on its own screen.
func test_the_leaderboard_lesson_shows_on_the_leaderboard_screen() -> void:
	assert_true(_rules.matches("leaderboard", "leaderboard", PackedStringArray()))
	assert_false(_rules.matches("leaderboard", "well", PackedStringArray()))
