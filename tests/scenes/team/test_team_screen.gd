extends GutTest
## E7-5: the Team tab picks up to 5 of the owned monsters, saved through the core.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const OWNED := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare", "moss_toad"]

var _main: Control
var _screen: TeamScreen
var _state: PlayerState
var _quits := 0


func before_each() -> void:
	_quits = 0


## Opens the Team tab for a player owning `owned`, with `team` already saved.
func _open(owned: Array = OWNED, team: Array = []) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for i in owned.size():
		data["monsters"][owned[i]] = {"level": 1 + i, "xp": 0, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	data["team"] = team
	_state = PlayerState.from_dict(data)
	assert_not_null(_state)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW + 50
	_main.quit_app = func() -> void: _quits += 1
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	_main.get_nav_bar().get_tab_button("team").pressed.emit()
	_screen = _main.get_team_screen()
	await wait_process_frames(3)


func _tap(id: String) -> void:
	_screen.get_row(id).pressed.emit()


func _team_ids() -> Array:
	return _state.get_team().map(func(unit: Dictionary) -> String: return unit["monster_id"])


func test_lists_the_owned_monsters_highest_level_first() -> void:
	await _open()
	assert_true(_screen.visible)
	var expected := OWNED.duplicate()
	expected.reverse()
	assert_eq(_screen.get_row_ids(), expected)
	assert_eq(_screen.get_count_text(), "Équipe : 0 / 5")


func test_a_tap_adds_to_the_team_through_the_core() -> void:
	await _open()
	watch_signals(_state)
	_tap("ember_fox")
	assert_signal_emit_count(_state, "changed", 1)
	assert_eq(_state.get_team(), [{"monster_id": "ember_fox", "row": 0, "col": 0}])
	assert_eq(_state.get_updated_at(), NOW + 50)
	assert_eq(_screen.get_status_text("ember_fox"), "En équipe")
	assert_true(_screen.get_row("ember_fox").button_pressed)
	assert_eq(_screen.get_count_text(), "Équipe : 1 / 5")


func test_the_others_are_marked_as_benched() -> void:
	await _open()
	_tap("ember_fox")
	for id: String in OWNED.slice(1):
		assert_eq(_screen.get_status_text(id), "Au banc", id)
		assert_false(_screen.get_row(id).button_pressed, id)
	assert_eq(_screen.get_hint_text(), "Les monstres au banc partent en expédition.")


func test_a_second_tap_sends_back_to_the_bench() -> void:
	await _open()
	_tap("ember_fox")
	_tap("ember_fox")
	assert_eq(_state.get_team(), [])
	assert_eq(_screen.get_status_text("ember_fox"), "Au banc")


func test_a_sixth_monster_is_refused_with_a_reason() -> void:
	await _open()
	for id: String in OWNED.slice(0, 5):
		_tap(id)
	watch_signals(_state)
	_tap("moss_toad")
	assert_signal_not_emitted(_state, "changed")
	assert_eq(_team_ids(), OWNED.slice(0, 5))
	assert_false(_screen.get_row("moss_toad").button_pressed)
	assert_eq(_screen.get_hint_text(), "Équipe complète : retirez d'abord un monstre.")
	assert_eq(PlayerState.validate(_state.to_dict()), PackedStringArray())


func test_units_that_stay_keep_their_cell_and_orders() -> void:
	var team := [{"monster_id": "ember_fox", "row": 1, "col": 2, "orders": {"target": "weakest"}},
			{"monster_id": "tide_sprite", "row": 0, "col": 1}]
	await _open(OWNED, team)
	_tap("granite_ram")
	_tap("tide_sprite")
	assert_eq(_state.get_team(), [team[0], {"monster_id": "granite_ram", "row": 0, "col": 0}])


func test_a_newcomer_takes_the_first_free_cell() -> void:
	var team := [{"monster_id": "ember_fox", "row": 0, "col": 0}]
	assert_eq(TeamPicks.toggled(team, "tide_sprite")[1], {"monster_id": "tide_sprite", "row": 0, "col": 1})
	assert_eq(team.size(), 1, "the input is not changed")


func test_the_screen_shows_the_saved_team_when_reopened() -> void:
	await _open()
	_tap("storm_hare")
	_main.show_home()
	assert_false(_screen.visible)
	_main.get_nav_bar().get_tab_button("team").pressed.emit()
	assert_eq(_screen.get_status_text("storm_hare"), "En équipe")


func test_a_new_player_is_told_there_is_nothing_yet() -> void:
	await _open([])
	assert_eq(_screen.get_row_ids(), [])
	assert_eq(_screen.get_hint_text(), "Aucun monstre capturé pour le moment.")


func test_targets_are_big_apart_and_above_the_navigation_bar() -> void:
	await _open()
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	var previous_end := -INF
	for id: String in _screen.get_row_ids():
		var rect := _screen.get_row(id).get_global_rect()
		assert_gte(rect.size.y, 48.0, id)
		assert_gte(rect.position.y - previous_end, 8.0, id)
		assert_gte(rect.position.x, screen.position.x, id)
		assert_lte(rect.end.x, screen.end.x, id)
		previous_end = rect.end.y
	var nav: Rect2 = _main.get_nav_bar().get_global_rect()
	var scroll: Control = _screen.get_node("Layout/Scroll")
	assert_lte(scroll.get_global_rect().end.y, nav.position.y)


func test_back_returns_home() -> void:
	await _open()
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(_main.is_home_shown())
	assert_false(_screen.visible)
	assert_eq(_quits, 0)
