extends GutTest
## E10-7: the guide over the real game, from Home to the team tab, and the tab hints.

const MAIN := "res://scenes/main.tscn"
const PATH := "user://test_tutorial_guide.cfg"
const NOW := 1796083200

var _main: Control
var _guide: TutorialGuide


func before_each() -> void:
	DirAccess.remove_absolute(PATH)
	var state := PlayerState.new_game(NOW)
	StarterTeam.load_from(DataLoader.new()).grant(state, NOW)
	_main = load(MAIN).instantiate()
	_main.player = state
	_main.tutorial = TutorialProgress.new(PATH)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	_guide = _main.get_guide()
	await wait_process_frames(3)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


## The guide shows `step`, highlighting `target` with its bubble clear of it.
func _expect(step: String, target: Control = null) -> void:
	await wait_process_frames(3)
	assert_eq(_guide.get_shown(), step)
	assert_eq(_guide.get_line_text(), tr("ui.tutorial.%s" % step))
	if target:
		assert_true(_guide.get_focus_rect().encloses(target.get_global_rect()), step)
		assert_false(_guide.get_bubble().get_global_rect().intersects(target.get_global_rect()),
				"the bubble hides the target of %s" % step)


func test_the_first_session_is_guided_to_the_team_tab() -> void:
	await _expect("home", _main.get_play_button())
	_main.get_play_button().pressed.emit()
	var map: CampaignScreen = _main.get_campaign()
	await wait_process_frames(2)
	await _expect("level", map.get_current_cell())
	map.get_current_cell().pressed.emit()
	var panel: LevelPanel = map.get_level_panel()
	await _expect("level", panel.get_fight_button())
	panel.get_fight_button().pressed.emit()
	await wait_process_frames(2)
	assert_false(_guide.visible, "the story lines come first")
	_main.get_dialogue().skip()
	var placement: PlacementScreen = _main.get_placement()
	await _expect("placement", placement.get_confirm_button())
	placement.get_confirm_button().pressed.emit()
	await _expect("fight")
	var fight: FightScreen = _main.get_fight()
	fight.result_delay = 0.0
	fight.get_replay().step(1000.0)
	await _expect("result")
	var result := fight.get_result_screen()
	for control: Control in [result.get_rewards().get_parent().get_parent(),
			result.get_home_button(), result.get_leave_button(), result.get_edit_team_button()]:
		assert_false(_guide.get_bubble().get_global_rect().intersects(control.get_global_rect()),
				"the gains and the way out stay free")
	_main.show_home()
	_main.get_dialogue().skip()
	await _expect("team", _main.get_nav_bar().get_tab_button("team"))
	_main.get_nav_bar().get_tab_button("team").pressed.emit()
	await wait_process_frames(3)
	assert_false(_guide.visible)
	assert_true(_main.tutorial.is_done())


func test_skip_ends_the_guide() -> void:
	await _expect("home")
	_guide.get_button().pressed.emit()
	assert_false(_guide.visible)
	assert_true(_main.tutorial.is_done())


func test_a_tab_explains_itself_once() -> void:
	_main.show_tab("grimoire")
	await _expect("grimoire")
	_guide.get_button().pressed.emit()
	assert_false(_guide.visible)
	_main.show_home()
	await _expect("home")
	_main.show_tab("grimoire")
	await wait_process_frames(3)
	assert_false(_guide.visible)
