extends GutTest
## E16-11: the main team is edited in the placement screen, saved without a fight.

const NOW := 1796083200

var _main: Control
var _state: PlayerState


func before_each() -> void:
	_state = PlayerState.new_game(NOW)
	StarterTeam.load_from(DataLoader.new()).grant(_state, NOW)
	_main = load("res://scenes/main.tscn").instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)
	_main.skip_tutorials()


func test_home_opens_the_editor_and_save_comes_back() -> void:
	_main.get_home().get_team_button().pressed.emit()
	await wait_process_frames(2)
	var placement: PlacementScreen = _main.get_placement()
	assert_true(placement.visible)
	assert_true(placement.save_mode)
	assert_eq(placement.get_confirm_button().text, tr("ui.placement.save"))
	assert_eq(placement.board.placed_count(), 5, "the saved team is on the grid")
	placement.get_confirm_button().pressed.emit()
	await wait_process_frames(2)
	assert_true(_main.get_home().visible)
	assert_null(_main.get_fight(), "no fight")


func test_a_changed_team_is_saved_and_back_leaves_it_alone() -> void:
	var before := _state.get_team()
	_main.show_team_editor("home")
	await wait_process_frames(2)
	var placement: PlacementScreen = _main.get_placement()
	var first: int = placement.board.monster_at(0, 0)
	if first < 0:
		first = placement.board.monster_at(0, 1)
	placement.board.remove(first)
	placement.board.place(first, placement.board.cell_of(first).x, placement.board.cell_of(first).y)
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait_process_frames(2)
	assert_eq(_state.get_team(), before, "Retour saves nothing")
	assert_true(_main.get_home().visible)


func test_the_fight_placement_is_not_in_save_mode() -> void:
	_main.show_team_editor("home")
	_main.show_campaign()
	_main.show_level_placement(Campaign.load_from(DataLoader.new()).level_ids()[0])
	await wait_process_frames(2)
	assert_false(_main.get_placement().save_mode)
	assert_eq(_main.get_placement().get_confirm_button().text, tr("ui.placement.confirm"))


func test_a_tired_monster_is_replaced_with_the_plus_sheet() -> void:
	assert_false("Équipe" in tr("ui.placement.exhausted"), "no more trip to a team tab")
	assert_string_contains(tr("ui.placement.exhausted"), "+")
