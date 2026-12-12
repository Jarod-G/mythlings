extends GutTest
## E16-9: the Conteur tab.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _screen: StorytellerScreen
var _state: PlayerState


func before_each() -> void:
	_state = PlayerState.new_game(NOW)
	_state.change_gear("scholar_hat", "common", 0, 1, NOW)
	_state.change_gear("duelist_hat", "rare", 2, 1, NOW)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.get_nav_bar().get_tab_button("storyteller").pressed.emit()
	_screen = _main.get_storyteller_screen()
	await wait_process_frames(2)


func _action(row: Control) -> Button:
	return row.find_child("Action", true, false)


func test_five_empty_slots_and_no_bonus() -> void:
	assert_true(_screen.visible)
	for slot: String in PlayerState.GEAR_SLOTS:
		var button := _screen.get_slot_button(slot)
		assert_string_starts_with(button.text, "+")
		assert_gte(button.size.x, 48.0)
		assert_true(Rect2(Vector2.ZERO, Vector2(360, 640)).encloses(button.get_global_rect()), slot)
	assert_eq(_screen.get_bonus_text(), tr("ui.conteur.no_bonus"))


func test_equip_compare_and_unequip() -> void:
	_screen.get_slot_button("hat").pressed.emit()
	var rows := _screen.get_sheet_rows()
	assert_eq(rows.map(func(row: Control) -> String: return row.get_meta(&"key")),
			["duelist_hat:rare:2", "scholar_hat:common:0"], "best first")
	_action(rows[1]).pressed.emit()
	assert_eq(_state.get_equipped()["hat"], "scholar_hat:common:0")
	assert_string_contains(_screen.get_bonus_text(), "ATQ +1 %")
	_screen.get_slot_button("hat").pressed.emit()
	rows = _screen.get_sheet_rows()
	var delta: Label = rows[0].find_child("Delta_atk", true, false)
	assert_string_starts_with(delta.text, "Écart : ATQ +", "the rare one is better")
	assert_eq(_action(rows[1]).text, "Retirer")
	_action(rows[1]).pressed.emit()
	assert_null(_state.get_equipped()["hat"])


func test_appearance_offers_the_unlocked_looks() -> void:
	_screen.get_appearance_button().pressed.emit()
	assert_eq(_screen.get_sheet_rows().map(func(row: Control) -> String: return row.get_meta(&"look")),
			["default"])
	_screen.close_sheet()
	assert_false(_screen.is_sheet_open())


func test_the_team_editor_is_one_tap_away() -> void:
	_screen.get_team_button().pressed.emit()
	await wait_process_frames(2)
	assert_true(_main.get_placement().visible)
	assert_true(_main.get_placement().save_mode)
	assert_false(_screen.visible)
	_main.get_placement().back_requested.emit()
	await wait_process_frames(2)
	assert_true(_screen.visible, "back where it came from")
