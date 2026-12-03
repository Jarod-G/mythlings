extends GutTest
## E10-64: Auto of the pre-fight composition: rows by role, fill, deterministic.


func _m(index: int, id: String, power: int, role: String, lineage := "totem_beast") -> Dictionary:
	return {"index": index, "monster_id": id, "power": power, "role": role, "lineage": lineage}


func _cell_of(result: Array[Dictionary], index: int) -> Vector2i:
	for entry in result:
		if entry["index"] == index:
			return Vector2i(entry["row"], entry["col"])
	return Vector2i(-1, -1)


func test_guardians_and_blades_stand_in_front_arcanists_and_stalkers_behind() -> void:
	var placed := [_m(0, "a", 100, "arcanist"), _m(1, "b", 90, "guardian"), _m(2, "c", 80, "stalker"),
			_m(3, "d", 70, "blade"), _m(4, "e", 60, "support")]
	var result := PlacementAuto.arrange(placed, [], 5, 2, 3)
	assert_eq(result.size(), 5)
	assert_eq(_cell_of(result, 1).x, 0, "guardian in front")
	assert_eq(_cell_of(result, 3).x, 0, "blade in front")
	assert_eq(_cell_of(result, 0).x, 1, "arcanist behind")
	assert_eq(_cell_of(result, 2).x, 1, "stalker behind")
	assert_eq(_cell_of(result, 4).x, 1, "the support goes where there is room, behind first")
	assert_lt(_cell_of(result, 1).y, _cell_of(result, 3).y, "strongest on the left")


func test_a_full_row_sends_the_overflow_to_the_other() -> void:
	var placed := []
	for i in 5:
		placed.append(_m(i, "g%d" % i, 100 - i, "guardian"))
	var result := PlacementAuto.arrange(placed, [], 5, 2, 3)
	var front := result.filter(func(e: Dictionary) -> bool: return e["row"] == 0)
	var back := result.filter(func(e: Dictionary) -> bool: return e["row"] == 1)
	assert_eq(front.size(), 3)
	assert_eq(back.size(), 2)


func test_empty_cells_are_filled_with_the_strongest_free_monsters() -> void:
	var placed := [_m(0, "a", 50, "guardian"), _m(1, "b", 40, "arcanist")]
	var free := [_m(2, "weak", 10, "blade"), _m(3, "strong", 90, "blade"), _m(4, "mid", 60, "support"),
			_m(5, "mid2", 55, "stalker"), _m(6, "mid3", 20, "binder")]
	var result := PlacementAuto.arrange(placed, free, 5, 2, 3)
	var ids: Array = result.map(func(e: Dictionary) -> int: return e["index"])
	ids.sort()
	assert_eq(ids, [0, 1, 3, 4, 5], "the three strongest joined the two placed")


func test_a_tie_in_power_keeps_the_lineage_already_present() -> void:
	var placed := [_m(0, "a", 50, "guardian", "colossus"), _m(1, "b", 40, "arcanist", "colossus")]
	var free := [_m(2, "x", 30, "blade", "sylph"), _m(3, "y", 30, "blade", "colossus"),
			_m(4, "z", 90, "stalker", "sylph")]
	var result := PlacementAuto.arrange(placed, free, 4, 2, 3)
	var ids: Array = result.map(func(e: Dictionary) -> int: return e["index"])
	assert_true(3 in ids and not 2 in ids, "equal power: the colossus joins, not the sylph")
	assert_true(4 in ids, "power still comes first")


func test_deterministic_and_input_order_does_not_matter() -> void:
	var placed := [_m(0, "a", 50, "guardian"), _m(1, "b", 50, "guardian")]
	var free := [_m(2, "c", 50, "blade"), _m(3, "d", 50, "blade"), _m(4, "e", 50, "blade")]
	var first := PlacementAuto.arrange(placed, free, 5, 2, 3)
	free.reverse()
	placed.reverse()
	var second := PlacementAuto.arrange(placed, free, 5, 2, 3)
	var key := func(r: Array[Dictionary]) -> Array:
		var cells := {}
		for e in r:
			cells[Vector2i(e["row"], e["col"])] = (e["index"] as int)
		return cells.keys().map(func(c: Vector2i) -> String: return "%d,%d" % [c.x, c.y])
	var ids := func(r: Array[Dictionary]) -> Array:
		var names := []
		for e in r:
			names.append("%d:%d,%d" % [e["index"], e["row"], e["col"]])
		names.sort()
		return names
	assert_eq(ids.call(first).size(), 5)
	assert_eq(ids.call(PlacementAuto.arrange(placed, free, 5, 2, 3)), ids.call(second), "same input, same answer")


func test_it_carries_no_orders() -> void:
	var placed := [{"index": 0, "monster_id": "a", "power": 5, "role": "blade", "lineage": "sylph",
			"orders": {"target": "weakest"}}]
	var result := PlacementAuto.arrange(placed, [], 5, 2, 3)
	assert_eq(result[0].keys().size(), 3, "index, row, col only")
	assert_false(result[0].has("orders"))


func test_fewer_monsters_than_the_team_leaves_cells_empty() -> void:
	var result := PlacementAuto.arrange([_m(0, "a", 5, "blade")], [_m(1, "b", 3, "support")], 5, 2, 3)
	assert_eq(result.size(), 2)
