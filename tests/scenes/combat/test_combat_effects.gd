extends GutTest
## E8-3: hit flash, KO dissolve, synergy pulse and Hollow palette in the replay.

const SCENE := "res://scenes/combat/combat_replay.tscn"
const LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"


func _view(monster_id: String = "ember_fox") -> CombatUnitView:
	var view := CombatUnitView.new()
	add_child_autofree(view)
	view.show_unit("p0", _unit("player", monster_id), "flame")
	return view


func _unit(side: String, monster_id: String) -> Dictionary:
	return {"side": side, "monster_id": monster_id, "hp": 10, "max_hp": 10, "energy": 0,
			"max_energy": 100, "shield": 0, "statuses": [], "alive": true}


func _units(side: String, ids: Array) -> Dictionary:
	var units := {}
	for i in ids.size():
		units["%s%d" % [side, i]] = _unit(side, ids[i])
	return units


func test_a_hit_flashes_then_fades() -> void:
	var view := _view()
	view.flash()
	assert_eq(view.get_effects().flash, CombatUnitView.HIT_FLASH_STRENGTH)
	await wait_seconds(CombatUnitView.HIT_FLASH_SECONDS + 0.1)
	assert_eq(view.get_effects().flash, 0.0)


func test_a_ko_dissolves_the_monster_then_hides_the_unit() -> void:
	var view := _view()
	var unit := _unit("player", "ember_fox")
	unit["alive"] = false
	view.refresh(unit, true)
	await wait_seconds(CombatUnitView.KO_SECONDS / 2.0)
	assert_between(view.get_effects().dissolve, 0.01, 0.99)
	await wait_seconds(CombatUnitView.KO_SECONDS)
	assert_eq(view.get_effects().dissolve, 1.0)
	assert_eq(view.modulate.a, 0.0)


func test_an_attack_after_a_flash_clears_it() -> void:
	var view := _view()
	view.flash()
	view.act(false)
	assert_eq(view.get_effects().flash, 0.0)


func test_the_effects_reach_the_sprite_and_the_badge() -> void:
	for id: String in ["ember_fox", "no_such_monster"]:
		var view := _view(id)
		var body: Control = view.placeholder.get_node("Body")
		assert_eq(body.material, view.get_effects(), id)
		for child: CanvasItem in body.get_children():
			assert_true(child.use_parent_material, "%s %s" % [id, child.name])


func test_two_of_a_lineage_pulse_on_their_side_only() -> void:
	var units := _units("player", ["ember_fox", "storm_hare", "granite_ram"])
	units.merge(_units("enemy", ["scarab_ward"]))
	assert_eq(UnitLooks.shared().glowing(units), ["player0", "player1"])


func test_each_unit_has_its_own_material() -> void:
	assert_ne(_view().get_effects(), _view().get_effects())


func test_only_hollow_enemies_are_dark() -> void:
	assert_true(UnitLooks.shared().is_hollow("hollow_slime"))
	assert_false(UnitLooks.shared().is_hollow("draugr_warrior"), "a collectible keeps its colors")
	assert_false(UnitLooks.shared().is_hollow("echo_sylve"), "a boss of an element keeps its colors")
	assert_true(_view("hollow_slime").get_effects().hollow)
	assert_false(_view("draugr_warrior").get_effects().hollow)


func test_the_replay_marks_the_synergies_of_its_log() -> void:
	var replay: CombatReplay = load(SCENE).instantiate()
	add_child_autofree(replay)
	replay.setup(JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH)))
	var units := {}
	for uid in ["p0", "p1", "p2", "p3", "p4", "e0", "e1", "e2", "e3", "e4"]:
		if replay.get_unit_view(uid):
			units[uid] = {"side": "player" if uid.begins_with("p") else "enemy",
					"monster_id": replay.get_unit_view(uid).placeholder.monster_id}
	var expected := UnitLooks.shared().glowing(units)
	assert_gt(expected.size(), 0)
	for uid: String in units:
		assert_eq(replay.get_unit_view(uid).get_effects().glow, uid in expected, uid)
