extends GutTest
## E10-49: the team screen's auto-fill, from power and roles only.


func _c(id: String, power: int, role: String) -> Dictionary:
	return {"monster_id": id, "power": power, "role": role}


## The monster ids of `team`, in alphabetical order.
func _ids(team: Array) -> Array:
	var ids := team.map(func(unit: Dictionary) -> String: return unit["monster_id"])
	ids.sort()
	return ids


func _unit(team: Array, id: String) -> Dictionary:
	return team.filter(func(unit: Dictionary) -> bool: return unit["monster_id"] == id)[0]


func test_picks_the_five_most_powerful() -> void:
	var owned := [_c("a", 900, "blade"), _c("b", 800, "guardian"), _c("c", 700, "support"),
			_c("d", 600, "arcanist"), _c("e", 500, "stalker"), _c("f", 400, "blade"),
			_c("g", 300, "blade")]
	assert_eq(_ids(TeamBuilder.auto_fill(owned)).size(), 5)
	assert_eq(_ids(TeamBuilder.auto_fill(owned)), ["a", "b", "c", "d", "e"])


func test_a_guardian_and_a_support_are_kept_when_owned() -> void:
	var owned := [_c("a", 900, "blade"), _c("b", 890, "blade"), _c("c", 880, "arcanist"),
			_c("d", 870, "stalker"), _c("e", 860, "blade"), _c("tank", 100, "guardian"),
			_c("heal", 90, "support")]
	var team := _ids(TeamBuilder.auto_fill(owned))
	assert_has(team, "tank")
	assert_has(team, "heal")
	assert_eq(team.size(), 5)
	assert_has(team, "a", "the strongest stay")
	assert_has(team, "b")
	assert_has(team, "c")


func test_nothing_is_forced_when_a_role_is_not_owned() -> void:
	var owned := [_c("a", 900, "blade"), _c("b", 800, "blade"), _c("c", 700, "arcanist"),
			_c("d", 600, "stalker"), _c("e", 500, "blade"), _c("f", 400, "binder")]
	assert_eq(_ids(TeamBuilder.auto_fill(owned)), ["a", "b", "c", "d", "e"])


func test_tanks_and_fighters_stand_in_front_ranged_and_support_behind() -> void:
	var owned := [_c("tank", 900, "guardian"), _c("blade", 800, "blade"),
			_c("stalk", 700, "stalker"), _c("mage", 600, "arcanist"), _c("heal", 500, "support")]
	var team := TeamBuilder.auto_fill(owned)
	for id in ["tank", "blade", "stalk"]:
		assert_eq(_unit(team, id)["row"], 0, id)
	for id in ["mage", "heal"]:
		assert_eq(_unit(team, id)["row"], 1, id)


func test_an_overflowing_row_spills_into_the_other() -> void:
	var owned := [_c("a", 900, "blade"), _c("b", 800, "blade"), _c("c", 700, "guardian"),
			_c("d", 600, "stalker"), _c("e", 500, "support")]
	var team := TeamBuilder.auto_fill(owned)
	var front := team.filter(func(unit: Dictionary) -> bool: return unit["row"] == 0)
	assert_eq(front.size(), 3)
	assert_eq(team.size(), 5)
	var cells := {}
	for unit in team:
		cells["%d,%d" % [unit["row"], unit["col"]]] = true
	assert_eq(cells.size(), 5, "no two units share a cell")


func test_fewer_than_five_owned_fills_what_there_is() -> void:
	var team := TeamBuilder.auto_fill([_c("a", 10, "blade"), _c("b", 20, "support")])
	assert_eq(_ids(team).size(), 2)
	assert_eq(TeamBuilder.auto_fill([]), [])


func test_ties_are_stable_and_the_result_is_deterministic() -> void:
	var owned := [_c("b", 500, "blade"), _c("a", 500, "blade"), _c("c", 500, "blade"),
			_c("e", 500, "blade"), _c("d", 500, "blade"), _c("f", 500, "blade")]
	var first := TeamBuilder.auto_fill(owned)
	assert_eq(_ids(first), ["a", "b", "c", "d", "e"], "ties break on the id")
	owned.reverse()
	assert_eq(TeamBuilder.auto_fill(owned), first)


func test_the_result_is_accepted_by_the_player_state() -> void:
	var data := PlayerState.new_game(1796083200).to_dict()
	var owned: Array = []
	for id in ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare", "moss_toad"]:
		data["monsters"][id] = {"level": 5, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": 1796083200}
	var state := PlayerState.from_dict(data)
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	for id: String in state.get_monster_ids():
		owned.append(_c(id, 100, catalog.get_def(id).role))
	var team := TeamBuilder.auto_fill(owned)
	assert_eq(state.set_team(team, 1796083201).size(), 0)
	assert_eq(state.get_team().size(), 5)
