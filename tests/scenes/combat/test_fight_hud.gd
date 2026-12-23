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


func test_each_place_has_its_own_props() -> void:
	var expected := {
		"well": ["well_rim", "chain", "rubble", "candles"],
		"echo": ["crystal", "runic_circle"],
		"titan": ["ash_crack", "pillar", "fallen_pillar", "glyph"],
	}
	for place: String in expected:
		for id: String in expected[place]:
			assert_has(FightProps.ids(place), id, place)
		for id in FightProps.ids(place):
			for other: String in FightBackdrop.PLACES:
				if other != place:
					assert_does_not_have(FightProps.ids(other), id, "%s only in %s" % [id, place])


func test_each_region_stands_on_its_own_picture() -> void:
	var seen := []
	for place: String in FightBackdrop.GROUNDS:
		var picture: Texture2D = load(FightBackdrop.GROUNDS[place])
		assert_eq(picture.get_size(), FightBackdrop.ART_SIZE, place)
		assert_does_not_have(seen, picture, place)
		seen.append(picture)
		assert_eq(FightProps.ids(place), [] as Array[String], "nothing drawn over: %s" % place)
	assert_eq(seen.size(), 4)
	var backdrop := _replay.get_backdrop()
	backdrop.set_place("amber_dunes")
	assert_eq(backdrop.get_picture(), load(FightBackdrop.GROUNDS["amber_dunes"]))
	backdrop.set_place("well")
	assert_null(backdrop.get_picture(), "the modes keep their drawn ground")


## Props keep to the sides and the band between the two grids.
func test_props_leave_the_grids_readable() -> void:
	for place: String in FightProps.LAYOUT:
		for prop: Array in FightProps.LAYOUT[place]:
			var on_a_side: bool = prop[1] <= 0.08 or prop[1] >= 0.9
			var between: bool = prop[2] >= 0.5 and prop[2] <= 0.63
			assert_true(on_a_side or between, "%s %s" % [place, prop])
			if not on_a_side and prop[0] in FightProps.CENTRE_PROPS:
				assert_between(prop[1], 0.45, 0.55, prop[0])


func test_the_echo_crystals_take_the_color_of_the_element() -> void:
	var backdrop := _replay.get_backdrop()
	backdrop.set_place("echo", "flame")
	var flame := backdrop.glow_color()
	backdrop.set_place("echo", "tide")
	assert_ne(backdrop.glow_color(), flame)
	assert_lte(backdrop.glow_color().v, FightBackdrop.MAX_VALUE + 0.01)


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
	assert_lte(view.get_combined_minimum_size().y, CombatReplay.CELL_SIZE.y)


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


func test_the_boss_is_drawn_three_times_bigger_without_its_own_hp_bar() -> void:
	_replay.set_place("titan")
	_replay.setup(_boss_log())
	await wait_process_frames(3)
	var boss := _replay.get_unit_view("e1")
	assert_true(boss.is_boss())
	assert_eq(boss.get_picture().size.y,
			(48.0 - CombatUnitView.HEADROOM) * CombatUnitView.BOSS_SCALE)
	assert_false(boss.placeholder.get_node("HpBar").visible)
	assert_false(_replay.get_unit_view("p0").is_boss())
	assert_true(_replay.get_boss_show().visible)


func test_a_boss_fight_fits_the_screen_and_popups_follow_the_boss() -> void:
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	_replay.reparent(frame)
	_replay.set_place("echo")
	_replay.setup(_boss_log())
	_replay.get_boss_show().settle()
	await wait_process_frames(3)
	var screen := Rect2(_replay.global_position, Vector2(360, 640))
	var picture := _replay.get_unit_view("e1").get_picture().get_global_rect()
	assert_true(screen.encloses(picture))
	assert_almost_eq(picture.get_center().x, screen.get_center().x, 2.0)
	assert_true(screen.encloses(_replay.get_unit_view("p0").get_global_rect()))
	assert_lt(picture.end.y, _replay.get_unit_view("p0").get_global_rect().position.y)
	_replay.step(1.0)
	var numbers := _replay.get_popups().get_popups().filter(
			func(label: Label) -> bool: return label.text == "-400")
	assert_eq(numbers.size(), 1)
	assert_gt(numbers[0].get_theme_font_size("font_size"),
			CombatPopups.FONT_SIZE[CombatPopups.Style.DAMAGE])
	assert_true(_replay.get_boss_show().is_bursting(), "the phase changed")


func test_reduce_motion_has_no_drop_and_no_burst() -> void:
	var kept := Motion.path
	Motion.path = "user://test_boss_motion.cfg"
	Motion.set_reduced(true)
	_replay.set_place("titan")
	_replay.setup(_boss_log())
	assert_eq(_replay.get_unit_view("e1").offset_transform_position, Vector2.ZERO)
	_replay.step(1.0)
	assert_false(_replay.get_boss_show().is_bursting())
	assert_false(_replay.get_effects().is_shaking())
	DirAccess.remove_absolute(Motion.path)
	Motion.path = kept
	Motion.load_setting()


func test_outside_the_boss_places_the_grid_is_the_usual_one() -> void:
	_replay.set_place("titan")
	_replay.setup(_boss_log())
	_replay.set_place("well")
	assert_false(_replay.get_boss_show().visible)
	assert_eq(_replay.get_cell("enemy", 1, 0).custom_minimum_size, CombatReplay.CELL_SIZE)


## #721: monsters at 2x, and two rows of five a side still fit the screen.
func test_the_monsters_are_twice_their_frame_and_both_teams_fit() -> void:
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	_replay.reparent(frame)
	_replay.setup(JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH)))
	await wait_process_frames(3)
	var screen := Rect2(_replay.global_position, frame.size)
	var rects: Array[Rect2] = []
	for uid: String in ["p0", "p1", "p2", "p3", "p4", "e0", "e1", "e2", "e3", "e4"]:
		var view := _replay.get_unit_view(uid)
		assert_eq(view.placeholder.display_scale, CombatUnitView.UNIT_SCALE, uid)
		assert_true(screen.encloses(view.get_global_rect()), "%s on screen" % uid)
		for other in rects:
			assert_false(other.intersects(view.get_global_rect()), "%s overlaps" % uid)
		rects.append(view.get_global_rect())


## Review of #745: the amounts start at the head, not over the face.
func test_amounts_start_at_the_head_of_the_monster_and_stay_on_screen() -> void:
	_replay.setup(JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH)))
	await wait_process_frames(3)
	_replay.step(1.1)
	var picture := _replay.get_unit_view("e0").get_picture().get_global_rect()
	var numbers := _replay.get_popups().get_popups().filter(
			func(label: Label) -> bool: return label.text == "-60")
	assert_eq(numbers.size(), 1)
	var number: Label = numbers[0]
	assert_lt(number.get_global_rect().get_center().y, picture.position.y + 1.0)
	assert_gte(number.global_position.y, _replay.global_position.y)


func test_the_top_line_shows_the_total_life_of_each_team() -> void:
	_replay.setup(_boss_log())
	assert_eq(_replay.get_team_life("player").ratio, 1.0)
	assert_eq(_replay.get_team_life("enemy").get_title(), "Ennemis")
	_replay.step(1.0)
	var enemy := _replay.get_team_life("enemy")
	assert_almost_eq(enemy.ratio, 0.6, 0.001)
	assert_gt(enemy.trail, enemy.ratio, "a pale trail follows")
	_replay.skip_to_result()
	assert_almost_eq(enemy.trail, 0.6, 0.001)


func test_a_boss_keeps_its_bar_and_hides_the_enemy_total() -> void:
	_replay.set_place("titan")
	_replay.setup(_boss_log())
	assert_eq(_replay.get_team_life("enemy").modulate.a, 0.0)
	_replay.set_place("well")
	assert_eq(_replay.get_team_life("enemy").modulate.a, 1.0)


func test_the_top_line_fits_the_screen_with_passer() -> void:
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	_replay.reparent(frame)
	_replay.setup(_boss_log(), {}, true)
	await wait_process_frames(3)
	var screen := Rect2(_replay.global_position, frame.size)
	var line_end := 0.0
	for part: Control in [_replay.get_skip_button(), _replay.get_pause_button(),
			_replay.get_team_life("player"), _replay.get_team_life("enemy")]:
		assert_true(screen.encloses(part.get_global_rect()), str(part.get_global_rect()))
		line_end = maxf(line_end, part.get_global_rect().end.y)
	assert_lte(line_end, _replay.get_unit_view("e1").get_global_rect().position.y)
