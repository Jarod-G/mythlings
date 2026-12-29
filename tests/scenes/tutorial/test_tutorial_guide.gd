extends GutTest
## E10-7: the guide over the real game, from Home to the team tab, and the tab hints.

const MAIN := "res://scenes/main.tscn"
const PATH := "user://test_tutorial_guide.cfg"
const NOW := 1796083200

var _main: Control
var _guide: TutorialGuide
var _viewport: SubViewport


func before_each() -> void:
	DirAccess.remove_absolute(PATH)
	var state := PlayerState.new_game(NOW)
	StarterTeam.load_from(DataLoader.new()).grant(state, NOW)
	_main = load(MAIN).instantiate()
	_main.player = state
	_main.tutorial = TutorialProgress.new(PATH)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	# In a viewport of its own, which takes the real taps pushed in it.
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(360, 640)
	add_child_autofree(_viewport)
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	_viewport.add_child(frame)
	frame.add_child(_main)
	_guide = _main.get_guide()
	await wait_process_frames(3)
	# The Storyteller's welcome comes first (E12-10); the tests start at the hand.
	_main.get_dialogue().skip()
	await wait_process_frames(2)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


## The guide shows `step`, highlighting `target` with its bubble clear of it.
func _expect(step: String, target: Control = null) -> void:
	await wait_process_frames(3)
	assert_eq(_guide.get_shown(), step)
	assert_eq(_guide.get_line_text(),
			tr(_main.tutorial.rules().step(step)["text_key"]).replace("{alert}", "").strip_edges())
	if target:
		assert_true(_guide.get_focus_rect().encloses(target.get_global_rect()), step)
		assert_false(_guide.get_bubble().get_global_rect().intersects(target.get_global_rect()),
				"the bubble hides the target of %s" % step)


func test_the_first_session_is_guided_to_the_team_tab() -> void:
	await _expect("first_session", _main.get_play_button())
	_main.get_play_button().pressed.emit()
	var map: CampaignScreen = _main.get_campaign()
	await wait_process_frames(2)
	await _expect("first_level", map.get_current_cell())
	map.get_current_cell().pressed.emit()
	var panel: LevelPanel = map.get_level_panel()
	await _expect("first_level", panel.get_fight_button())
	panel.get_fight_button().pressed.emit()
	await wait_process_frames(2)
	assert_false(_guide.visible, "the story lines come first")
	_main.get_dialogue().skip()
	var placement: PlacementScreen = _main.get_placement()
	await _expect("first_placement", placement.get_confirm_button())
	placement.get_confirm_button().pressed.emit()
	await _expect("first_fight")
	var fight: FightScreen = _main.get_fight()
	fight.result_delay = 0.0
	fight.get_replay().step(1000.0)
	await _expect("first_result")
	var result := fight.get_result_screen()
	for control: Control in [result.get_rewards().get_parent().get_parent(),
			result.get_home_button(), result.get_leave_button(), result.get_edit_team_button()]:
		assert_false(_guide.get_bubble().get_global_rect().intersects(control.get_global_rect()),
				"the gains and the way out stay free")
	_main.show_home()
	_main.get_dialogue().skip()
	await _expect("first_team", _main.get_home().get_team_button())
	_main.get_home().get_team_button().pressed.emit()
	# The team of five is full: its lesson (E12-6) follows, one line per visit of the tab.
	await _expect("team_rows")
	_guide.get_button().pressed.emit()
	await wait_process_frames(3)
	assert_false(_guide.visible, "the next line waits for the next visit of the tab")


func test_skip_ends_the_guide() -> void:
	await _expect("first_session")
	_guide.get_button().pressed.emit()
	assert_false(_guide.visible)
	assert_true(_main.tutorial.is_done())


func test_a_tab_explains_itself_once() -> void:
	_main.show_tab("grimoire")
	await _expect("grimoire")
	_guide.get_button().pressed.emit()
	assert_false(_guide.visible)
	_main.show_home()
	await _expect("first_session")
	_main.show_tab("grimoire")
	await wait_process_frames(3)
	assert_false(_guide.visible)


func test_next_closes_a_line_that_points_at_nothing() -> void:
	await _expect("first_session")
	assert_false(_guide.get_next_button().visible, "the target is the way on")
	_main.get_play_button().pressed.emit()
	_main.get_campaign().get_current_cell().pressed.emit()
	_main.get_campaign().get_level_panel().get_fight_button().pressed.emit()
	_main.get_dialogue().skip()
	_main.get_placement().get_confirm_button().pressed.emit()
	await _expect("first_fight")
	assert_true(_guide.get_next_button().visible)
	_guide.get_next_button().pressed.emit()
	assert_false(_guide.visible)
	assert_false(_main.tutorial.is_done())


func test_the_book_replays_a_tutorial() -> void:
	await _expect("first_session")
	_guide.get_button().pressed.emit()
	_main.show_book()
	var book: BookScreen = _main.get_book()
	book.get_replays_button().pressed.emit()
	assert_true(book.is_showing_replays())
	_main.go_back()
	assert_false(book.is_showing_replays())
	assert_true(book.visible)
	book.get_replays_button().pressed.emit()
	_main.show_tab("grimoire")
	book.get_replay_button("first_session").pressed.emit()
	assert_false(book.visible)
	assert_true(_main.is_home_shown())
	await _expect("first_session", _main.get_play_button())


## E12-10: the forced path.
func test_the_first_steps_are_forced_and_take_every_touch_outside_their_control() -> void:
	var rules: Tutorials = _main.tutorial.rules()
	for step in ["first_session", "first_level", "first_placement", "first_team"]:
		assert_true(rules.is_forced(step), step)
	assert_false(rules.is_forced("grimoire"))
	await _expect("first_session", _main.get_play_button())
	assert_true(_guide.is_blocking())
	assert_false(_guide.get_button().visible, "no skip on the forced path")
	# The four pieces leave the control itself free and cover the rest of the screen.
	var focus := _guide.get_focus_rect()
	var area := 0.0
	for child in _guide.get_children():
		if child is Control and child != _guide.get_bubble() and (child as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			var rect := Rect2(child.position, child.size)
			assert_false(rect.intersects(focus), "a blocker over the control")
			area += rect.get_area()
	# The control and the settings button of Home (for "Passer le tutoriel") are the two holes.
	var settings: Rect2 = _guide.get_global_transform().affine_inverse() 			* _main.get_home().get_settings_button().get_global_rect()
	assert_almost_eq(area, _guide.size.x * _guide.size.y - focus.get_area() 			- settings.grow(2.0).get_area(), 2.0)


func test_a_forced_step_whose_control_is_missing_is_passed_not_locked() -> void:
	await _expect("first_session", _main.get_play_button())
	_main.get_play_button().hide()
	await wait_process_frames(2)
	assert_false(_guide.is_blocking(), "nothing to point at: nothing blocked")
	await wait_seconds(TutorialGuide.MISSING_SECONDS + 0.5)
	assert_ne(_main.tutorial.rules().step("first_session")["next"], "")
	assert_ne(_guide.get_shown(), "first_session", "passed after the delay")
	_main.get_play_button().show()


func test_the_forced_path_resumes_after_a_restart() -> void:
	await _expect("first_session", _main.get_play_button())
	_main.get_play_button().pressed.emit()
	await wait_process_frames(2)
	await _expect("first_level", _main.get_campaign().get_current_cell())
	var again := TutorialProgress.new(PATH)
	assert_eq(again.visit("level"), "first_level", "the step is saved")


func test_passer_le_tutoriel_in_the_settings_ends_everything() -> void:
	await wait_process_frames(3)
	_main.get_home().get_settings_button().pressed.emit()
	assert_true(_main.get_home().get_skip_tutorial_button().visible, "a tutorial is running")
	_main.get_home().get_skip_tutorial_button().pressed.emit()
	await wait_process_frames(3)
	assert_true(_main.tutorial.is_done())
	assert_eq(_guide.get_shown(), "")
	assert_false(_guide.is_blocking())
	assert_false(_main.get_home().get_skip_tutorial_button().visible)


## A real tap, not `pressed.emit()`: the blockers must leave the settings button reachable.
func _tap(at: Vector2) -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		_viewport.push_input(click)
		await wait_process_frames(1)


func test_a_real_tap_reaches_the_settings_button_on_the_forced_home_step() -> void:
	await _expect("first_session", _main.get_play_button())
	assert_true(_guide.is_blocking())
	await _tap(_main.get_home().get_settings_button().get_global_rect().get_center())
	assert_true(_main.get_home().is_settings_open(), "Passer le tutoriel can be reached")
	assert_true(_main.get_home().get_skip_tutorial_button().visible)


func test_a_real_tap_elsewhere_is_taken_by_the_guide() -> void:
	await _expect("first_session", _main.get_play_button())
	await _tap(_main.get_home().get_quests_button().get_global_rect().get_center())
	assert_false(_main.get_home().is_settings_open())
	assert_false(_main.get_home().get_quests_button().button_pressed)


## E10-64 with E12-10: the forced placement step leaves Auto, the cells, the panel and Retour reachable.
func test_the_forced_placement_step_takes_real_taps_on_auto_the_panel_and_retour() -> void:
	await _expect("first_session", _main.get_play_button())
	_main.get_play_button().pressed.emit()
	await wait_process_frames(2)
	var map: CampaignScreen = _main.get_campaign()
	map.get_current_cell().pressed.emit()
	map.get_level_panel().get_fight_button().pressed.emit()
	await wait_process_frames(2)
	_main.get_dialogue().skip()
	var placement: PlacementScreen = _main.get_placement()
	await _expect("first_placement")
	assert_true(_guide.is_blocking())
	assert_gt(placement.get_enemy_slots().size(), 0, "the enemies of the level stand opposite")
	# Auto, a cell, an order of the panel, then Retour: all by real taps.
	await _tap(placement.get_auto_button().get_global_rect().get_center())
	assert_true(placement.board.is_complete(), "Auto answered a real tap")
	await _tap(placement.get_cell(0, 0).get_global_rect().get_center())
	await wait_process_frames(2)
	assert_true(placement.get_order_panel().visible, "the panel opened")
	assert_eq(placement.get_selected(), placement.board.monster_at(0, 0))
	await _tap(placement.get_order_panel().get_button("weakest").get_global_rect().get_center())
	assert_eq(placement.board.order_of(placement.get_selected(), "target"), "weakest")
	await wait_process_frames(2)
	await _tap(placement.get_back_button().get_global_rect().get_center())
	await wait_process_frames(2)
	assert_false(placement.visible, "Retour answered a real tap")


## E12-10 part 2: the Storyteller's welcome, once.
func test_the_welcome_comes_once_before_the_hand() -> void:
	# The fixture skipped it; a second start of the same game does not show it again.
	assert_true(_main.story_seen.is_seen("welcome", "first"))
	assert_false(_main.get_dialogue().visible)


## A player who won level 1 (the first path is over) and has something to level up, a chest and a quest.
func _veteran() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["campaign"]["stars"]["dunes_01"] = 1
	data["currencies"]["gold"] = 10000
	data["currencies"]["souls"] = 10000
	var state := PlayerState.from_dict(data)
	StarterTeam.load_from(DataLoader.new()).grant(state, NOW)
	# A monster off the team: it goes on expedition, which fills the chest.
	var bench := state.to_dict()
	bench["monsters"]["scarab_ward"] = {"level": 1, "stars": 1, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	state = PlayerState.from_dict(bench)
	if is_instance_valid(_main):
		_main.get_parent().get_parent().queue_free()
	await wait_process_frames(1)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(360, 640)
	add_child_autofree(_viewport)
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	_viewport.add_child(frame)
	_main = load(MAIN).instantiate()
	_main.player = state
	_main.tutorial = TutorialProgress.new(PATH)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	frame.add_child(_main)
	_guide = _main.get_guide()
	await wait_process_frames(4)


func test_the_first_level_up_is_guided_from_the_tab_to_the_button() -> void:
	DirAccess.remove_absolute(PATH)
	await _veteran()
	assert_eq(_guide.get_shown(), "first_levelup", "the Grimoire tab with its '!'")
	assert_true(_guide.is_blocking())
	await _tap(_main.get_nav_bar().get_tab_button("grimoire").get_global_rect().get_center())
	await wait_process_frames(4)
	assert_eq(_guide.get_shown(), "first_levelup_card")
	var card: Button = _main.get_grimoire().get_cell(_main._first_to_level())
	assert_true(_guide.get_focus_rect().encloses(card.get_global_rect()))
	await _tap(card.get_global_rect().get_center())
	await wait_process_frames(6)
	assert_true(_main.get_grimoire().is_sheet_open())
	assert_eq(_guide.get_shown(), "first_levelup_button")
	var button: Button = _main.get_grimoire().get_upgrade_screen().get_level_button()
	assert_true(_guide.get_focus_rect().encloses(button.get_global_rect()))
	var level: int = _main.player.get_monster(_main._first_to_level())["level"]
	# A short tap does not press a hold button: the step goes on, nothing was levelled.
	await _tap(button.get_global_rect().get_center())
	await wait_process_frames(4)
	assert_eq(_main.player.get_monster(_main._first_to_level())["level"], level)
	assert_eq(_guide.get_shown(), "first_levelup_button", "a tap is not a level")
	assert_false(_main.tutorial.is_done("first_levelup"))
	# The hold levels up, and only then does the guide step aside.
	button.long_pressed.emit()
	await wait_process_frames(4)
	assert_gt(_main._level_sum(), _main.player.get_monster_ids().size(), "a level was gained")
	assert_eq(_guide.get_shown(), "")
	assert_true(_main.tutorial.is_done("first_levelup"))


func test_the_chest_and_the_first_quest_are_pointed_once() -> void:
	DirAccess.remove_absolute(PATH)
	await _veteran()
	_main.tutorial.skip("first_levelup")
	# The gains of the launch were offered in a popup; closed, they wait in the chest.
	_main.get_expedition_popup().hide()
	_main.clock = func() -> int: return NOW + 7200
	_main._refresh_chest()
	await wait_process_frames(4)
	assert_eq(_guide.get_shown(), "first_chest")
	await _tap(_main.get_home().get_chest().get_global_rect().get_center())
	await wait_process_frames(4)
	assert_true(_main.tutorial.is_done("first_chest"), "the chest was touched")


func test_the_alert_marker_shows_the_real_mark_inline() -> void:
	DirAccess.remove_absolute(PATH)
	await _veteran()
	assert_eq(_guide.get_shown(), "first_levelup")
	assert_string_contains(_guide._line.text, "[img=16x16]res://assets/sprites/ui/icons/alert_16.png")
	assert_eq(_guide.get_line_text(), "Cette pastille signale un monstre qui peut progresser. Touchez la même en bas, sur le Grimoire.")
	assert_true(ResourceLoader.exists(UiIcons.PATH % ["alert", 16]))


func test_passer_le_tutoriel_stays_while_a_forced_tutorial_is_left() -> void:
	DirAccess.remove_absolute(PATH)
	await _veteran()
	_main.get_home().get_settings_button().pressed.emit()
	assert_true(_main.get_home().get_skip_tutorial_button().visible, "first_levelup still blocks")
	_main.tutorial.skip("first_levelup")
	_main.tutorial.skip("first_chest")
	_main.tutorial.skip("first_quests")
	_main._refresh_badges()
	assert_false(_main.get_home().get_skip_tutorial_button().visible)


func test_a_player_who_already_levelled_collected_or_claimed_is_not_walked_through_it() -> void:
	DirAccess.remove_absolute(PATH)
	var data := PlayerState.new_game(NOW).to_dict()
	data["campaign"]["stars"]["dunes_01"] = 1
	var state := PlayerState.from_dict(data)
	StarterTeam.load_from(DataLoader.new()).grant(state, NOW)
	var levelled := state.to_dict()
	var id: String = levelled["monsters"].keys()[0]
	levelled["monsters"][id]["level"] = 4
	levelled["expeditions"]["last_collected_at"] = levelled["created_at"] + 86400
	state = PlayerState.from_dict(levelled)
	var progress := TutorialProgress.new(PATH)
	_main.player = state
	_main.tutorial = progress
	_main._skip_what_was_done()
	assert_true(progress.is_done("first_levelup"), "a monster was levelled")
	assert_true(progress.is_done("first_chest"), "the chest was collected")
	assert_false(progress.is_done("first_quests"), "no quest claimed")


func test_facts_are_not_computed_once_their_tutorials_are_over() -> void:
	DirAccess.remove_absolute(PATH)
	await _veteran()
	for id in ["first_levelup", "first_chest", "first_quests"]:
		_main.tutorial.skip(id)
	assert_false(_main._fact_wanted("can_level"))
	assert_false(_main._fact_wanted("chest_ready"))
	assert_false(_main._fact_wanted("claimable_quest"))
	var started := Time.get_ticks_usec()
	for i in 200:
		_guide.facts_source.call()
	assert_lt((Time.get_ticks_usec() - started) / 200.0, 1500.0, "microseconds per frame, with none left")


func test_a_replay_of_the_level_up_step_measures_from_its_new_start() -> void:
	DirAccess.remove_absolute(PATH)
	await _veteran()
	_main._step_baseline["first_levelup_button"] = 0  # left over from a first run
	_main._guide.step_started.emit("first_levelup_button")
	assert_false(_main._step_baseline.has("first_levelup_button"), "reset when the step starts")
	assert_false(_main._guide.done_source.call("first_levelup_button"), "no level gained since it came up")


## E12-10: the end of the guided first session.
func test_the_storyteller_sends_a_welcomed_player_off_once_the_first_level_up_is_done() -> void:
	assert_true(_main.story_seen.is_seen("welcome", "first"))
	var souls: int = _main.player.get_currency("souls")
	assert_false(_main.get_dialogue().visible)
	_main.tutorial.skip("first_session")
	_main.tutorial.skip("first_levelup")
	_main._refresh_badges()
	assert_true(_main.get_dialogue().visible, "the closing line")
	assert_eq(_main.get_dialogue().get_line_text(), tr("dialogue.closing_1.text"))
	assert_eq(_main.player.get_currency("souls"), souls + 500, "the reward is paid")
	var button_y: float = _main.get_dialogue().get_next_button().global_position.y
	_main.get_dialogue().next()
	_main.get_dialogue().next()
	await wait_process_frames(2)
	assert_almost_eq(_main.get_dialogue().get_next_button().global_position.y, button_y, 0.5, "buttons stay put")
	assert_eq(_main.get_dialogue().get_text_alignment(), VERTICAL_ALIGNMENT_TOP, "written from the top")
	assert_eq(_main.get_dialogue().get_line_text(), "Pour votre départ : +500 !")
	assert_true(_main.get_dialogue().get_line_markup().contains("[img"), "with the Souls icon")
	_main.get_dialogue().skip()
	_main._refresh_badges()
	assert_false(_main.get_dialogue().visible, "only once")


func test_a_player_who_skips_the_tutorial_is_not_sent_off_with_a_speech() -> void:
	_main.skip_tutorials()
	await wait_process_frames(2)
	assert_false(_main.get_dialogue().visible)
	_main._refresh_badges()
	assert_false(_main.get_dialogue().visible)


func test_a_veteran_never_welcomed_never_gets_the_closing_line() -> void:
	DirAccess.remove_absolute(PATH)
	await _veteran()
	_main.tutorial.skip("first_levelup")
	_main._refresh_badges()
	assert_false(_main.get_dialogue().visible)


func test_the_reward_amount_is_in_the_data() -> void:
	var balance := DataLoader.new().load_table("balance")
	assert_true(balance.has("tutorial_reward_souls"))
	assert_eq(int(balance["tutorial_reward_souls"]["value"]), 500)
