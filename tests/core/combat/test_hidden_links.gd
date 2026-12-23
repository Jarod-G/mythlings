extends GutTest
## E3-5: pairs of the same myth, adjacent on the grid, start with a shield.

var loader: DataLoader
var links: HiddenLinks
var engine: CombatEngine


func before_all() -> void:
	loader = DataLoader.new()
	links = HiddenLinks.load_from(loader)
	engine = CombatEngine.load_from(loader)


func _unit(id: String, row: int, col: int) -> Dictionary:
	return {"monster_id": id, "level": 10, "row": row, "col": col}


## A fight with the Egyptian pair on (0, 0) and the cell `second` (x = col, y = row).
func _fight_input(second: Vector2i) -> Dictionary:
	var player := [_unit("sun_cobra", 0, 0), _unit("bennu_phoenix", second.y, second.x)]
	for spec: Array in [["granite_ram", 1, 2], ["moss_toad", 1, 0], ["tide_sprite", 1, 1]]:
		player.append(_unit(spec[0], spec[1], spec[2]))
	return {"version": 1, "mode": "tower", "seed": 4, "teams": {"player": player,
			"enemy": [_unit("ember_fox", 0, 1)]}}


func _link_shields(combat_log: Dictionary) -> Array:
	return combat_log["events"].filter(func(e: Dictionary) -> bool:
		return e["type"] == "shield" and e["cause"] == "link")


func test_the_data_is_valid() -> void:
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(links.ids().size(), 8)


func test_adjacent_pairs_are_active_and_others_not() -> void:
	var active := links.active([_unit("sun_cobra", 0, 0), _unit("bennu_phoenix", 0, 1)])
	assert_eq(active.size(), 1)
	assert_eq([active[0]["id"], active[0]["units"]], ["solar_court", [0, 1]])
	for cell: Vector2i in [Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		assert_eq(links.active([_unit("sun_cobra", 0, 0),
				_unit("bennu_phoenix", cell.y, cell.x)]), [], str(cell))
	assert_eq(links.active([_unit("sun_cobra", 0, 0), _unit("ember_fox", 0, 1)]), [])


func test_an_active_link_shields_both_units_at_the_start() -> void:
	var input := _fight_input(Vector2i(1, 0))
	var combat_log := engine.simulate(input)
	var shields := _link_shields(combat_log)
	assert_eq(shields.map(func(e: Dictionary) -> String: return e["targets"][0]["uid"]),
			["p0", "p1"])
	assert_eq(shields[0]["t"], 0.0)
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, engine.time_limit),
			PackedStringArray())


func test_no_shield_when_apart_and_the_same_log_twice() -> void:
	assert_eq(_link_shields(engine.simulate(_fight_input(Vector2i(2, 0)))), [])
	assert_eq(engine.simulate(_fight_input(Vector2i(1, 0))), engine.simulate(_fight_input(Vector2i(1, 0))))


func test_enemies_link_too() -> void:
	var input := _fight_input(Vector2i(2, 0))
	input["teams"]["enemy"] = [_unit("tupilaq", 0, 0), _unit("amarok_wolf", 0, 1)]
	assert_eq(_link_shields(engine.simulate(input)).size(), 2)


func test_every_link_has_its_french_lore() -> void:
	var text := FileAccess.get_file_as_string("res://data/i18n/strings.csv")
	for id in links.ids():
		assert_string_contains(text, "\nlink.%s.name," % id)
		assert_string_contains(text, "\nlink.%s.lore," % id)


func test_bad_rows_are_reported() -> void:
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	var balance := DataLoader.new().load_table("balance")
	for bad: Dictionary in [{"monster_a": "nobody"}, {"monster_b": "sun_cobra"}, {"shield": 0.5},
			{"shield": 0.0}]:
		var row := {"id": "x", "monster_a": "sun_cobra", "monster_b": "bennu_phoenix",
				"shield": 0.1}
		row.merge(bad, true)
		var errors := DataLoader.new()
		var broken := HiddenLinks.new(errors, {"x": row}, catalog, balance)
		assert_eq(broken.ids().size(), 0, str(bad))
		assert_gt(errors.errors.size(), 0, str(bad))


## #874: the placement hints at a link whose two monsters are both there but apart.
func test_separated_lists_linked_monsters_that_are_not_side_by_side() -> void:
	var links := HiddenLinks.load_from(DataLoader.new())
	var apart := [{"monster_id": "sun_cobra", "row": 0, "col": 0},
			{"monster_id": "bennu_phoenix", "row": 0, "col": 2}]
	assert_eq(links.separated(apart), [{"id": "solar_court", "units": [0, 1]}])
	apart[1]["col"] = 1
	assert_eq(links.separated(apart), [], "side by side: active, not separated")
	assert_eq(links.separated(apart.slice(0, 1)), [], "one of them alone")
	assert_almost_eq(links.shield("solar_court"), 0.08, 0.0001)
