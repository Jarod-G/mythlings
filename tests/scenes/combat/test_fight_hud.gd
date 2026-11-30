extends GutTest
## E10-20: the scenery per place, the unit plates, the fight clock and the boss bar.

const SCENE := "res://scenes/combat/combat_replay.tscn"
const LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"
const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _replay: CombatReplay


func before_each() -> void:
	_replay = load(SCENE).instantiate()
	add_child_autofree(_replay)


## A boss alone against one monster, changing phase after a hit.
func _boss_log() -> Dictionary:
	var boss := {"uid": "e1", "side": "enemy", "row": 0, "col": 1}
	var fox := {"uid": "p0", "side": "player", "row": 0, "col": 0}
	var spawn := {"type": "spawn", "t": 0.0, "level": 25, "energy": 0, "max_energy": 100,
			"shield": 0}
	return {"events": [
		spawn.merged({"actor": fox, "monster_id": "ember_fox", "hp": 100, "max_hp": 100}),
		spawn.merged({"actor": boss, "monster_id": "cinder_titan", "hp": 1000, "max_hp": 1000}),
		{"type": "damage", "t": 1.0, "actor": fox, "targets": [boss], "amount": 400, "hp": 600,
				"shield": 0, "cause": "basic"},
		{"type": "phase", "t": 1.0, "actor": boss, "targets": [], "phase": 2},
		{"type": "end", "t": 75.0, "actor": null, "targets": [], "winner": "none"},
	]}


func test_each_place_has_its_own_muted_scenery() -> void:
	var seen := []
	for place: String in FightBackdrop.PLACES + ["nowhere"]:
		_replay.set_place(place, "flame")
		var backdrop := _replay.get_backdrop()
		var colors := backdrop.colors()
		assert_does_not_have(seen, colors["ground"], place)
		seen.append(colors["ground"])
		for key: String in ["ground", "shade", "light", "detail", "mist"]:
			assert_lte(colors[key].v, FightBackdrop.MAX_VALUE + 0.01, "%s %s" % [place, key])
			assert_lte(colors[key].s, 0.75, "%s %s" % [place, key])
		await wait_process_frames(2)
	assert_eq(_replay.get_backdrop().get_place(), FightBackdrop.FOREST)


func test_the_echo_takes_the_color_of_the_element() -> void:
	var backdrop := _replay.get_backdrop()
	backdrop.set_place("echo", "flame")
	var flame: Color = backdrop.colors()["ground"]
	backdrop.set_place("echo", "tide")
	assert_ne(backdrop.colors()["ground"], flame)
	backdrop.set_reduce_motion(true)
	assert_false(backdrop.is_processing())


func test_the_scenery_follows_the_reduce_motion_setting() -> void:
	var path := Motion.path
	Motion.path = "user://test_fight_motion.cfg"
	Motion.set_reduced(true)
	var still: CombatReplay = load(SCENE).instantiate()
	add_child_autofree(still)
	assert_false(still.get_backdrop().is_processing())
	Motion.set_reduced(false)
	var moving: CombatReplay = load(SCENE).instantiate()
	add_child_autofree(moving)
	assert_true(moving.get_backdrop().is_processing())
	DirAccess.remove_absolute(Motion.path)
	Motion.path = path
	Motion.load_setting()


func test_the_clock_follows_the_fight() -> void:
	_replay.setup(_boss_log())
	assert_eq(_replay.get_clock_text(), "0:00")
	_replay.step(61.5)
	assert_eq(_replay.get_clock_text(), "1:01")
	_replay.skip_to_result()
	assert_eq(_replay.get_clock_text(), "1:15")


func test_the_titan_has_a_boss_bar_with_its_phases() -> void:
	_replay.set_place("titan", "flame")
	_replay.setup(_boss_log())
	var bar := _replay.get_boss_bar()
	assert_true(bar.visible)
	assert_eq(bar.get_name_text(), tr("monster.cinder_titan.name"))
	assert_eq(bar.get_thresholds().size(), 2)
	assert_eq(bar.get_phase_text(), "Phase 1 / 3")
	_replay.step(1.0)
	assert_eq(bar.get_hp_percent(), 60.0)
	assert_eq(bar.get_phase_text(), "Phase 2 / 3")
	_replay.set_place("titan", "flame")
	assert_eq(bar.get_phase_text(), "Phase 2 / 3", "set up again midway")


func test_the_echo_boss_bar_has_no_phases_and_other_fights_no_bar() -> void:
	_replay.setup(_boss_log())
	_replay.set_place("echo", "flame")
	assert_true(_replay.get_boss_bar().visible)
	assert_eq(_replay.get_boss_bar().get_phase_text(), "")
	_replay.set_place("amber_dunes")
	assert_false(_replay.get_boss_bar().visible)
	_replay.set_place("titan")
	_replay.setup(JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH)))
	assert_false(_replay.get_boss_bar().visible, "five enemies")


func test_statuses_are_icons_and_units_fit_their_cells() -> void:
	_replay.setup(JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH)))
	_replay.step(2.6)
	var view := _replay.get_unit_view("e4")
	assert_eq(view.get_status_icons().size(), 1)
	var icon: TextureRect = view.get_status_icons()[0]
	assert_eq(icon.texture, UiIcons.texture("status_stun"))
	assert_eq(icon.tooltip_text, "Étourdi")
	for status: String in CombatLogValidator.STATUSES:
		assert_not_null(UiIcons.texture("status_" + status), status)
	await wait_process_frames(2)
	assert_lte(view.get_combined_minimum_size().y, 96.0)


func test_a_campaign_fight_shows_its_region() -> void:
	var state := PlayerState.new_game(NOW)
	StarterTeam.load_from(DataLoader.new()).grant(state, NOW)
	var main: Control = load(MAIN).instantiate()
	main.player = state
	main.clock = func() -> int: return NOW
	add_child_autofree(main)
	main.show_campaign()
	main.show_level_placement("dunes_01")
	main.get_dialogue().skip()
	main.get_placement().get_confirm_button().pressed.emit()
	assert_eq(main.get_fight().get_replay().get_backdrop().get_place(), "amber_dunes")
