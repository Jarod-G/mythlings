extends GutTest
## E4-6 on screen: the game opens the save, offers the expedition gains and saves them collected.

const MAIN := "res://scenes/main.tscn"
const DIR := "user://test_expeditions"
const PATH := DIR + "/save.dat"
const NOW := 1796083200
const HOUR := 3600

var _main: Control
var _now := NOW
var _quits := 0


func before_each() -> void:
	_now = NOW
	_quits = 0
	DirAccess.make_dir_recursive_absolute(DIR)
	_clear()


func after_all() -> void:
	_clear()
	DirAccess.remove_absolute(DIR)


func _clear() -> void:
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


## Writes a save owning two bench monsters, last collected at NOW.
func _write_save() -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for id in ["ember_fox", "tide_sprite"]:
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	var file := FileAccess.open_encrypted_with_pass(PATH, FileAccess.WRITE, "test-key")
	file.store_string(JSON.stringify(data))
	file.close()


func _open() -> void:
	_main = load(MAIN).instantiate()
	_main.save = GameSave.new(PATH, "test-key")
	_main.clock = func() -> int: return _now
	_main.quit_app = func() -> void: _quits += 1
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func _saved_state() -> PlayerState:
	return GameSave.new(PATH, "test-key").open(_now)


func test_opening_after_an_absence_shows_the_gains() -> void:
	_write_save()
	_now = NOW + 3 * HOUR + 5 * 60
	await _open()
	var popup: ExpeditionPopup = _main.get_expedition_popup()
	assert_true(popup.visible)
	assert_eq(popup.get_duration_text(), "3 h 05 d'absence · 2 monstres en expédition")
	assert_eq(popup.get_tile_texts(),
			{"gold": "+60", "essences": "+2", "souls": "+122", "cloth": "+1"})
	assert_eq(_saved_state().get_currency("gold"), 0, "nothing before collecting")


func test_collecting_saves_the_gains_once() -> void:
	_write_save()
	_now = NOW + 8 * HOUR
	await _open()
	_now += 30
	_main.get_expedition_popup().get_collect_button().pressed.emit()
	assert_false(_main.get_expedition_popup().visible)
	var saved := _saved_state()
	assert_eq(saved.get_currency("gold"), 160)
	assert_eq(saved.get_currency("souls"), 320)
	assert_eq(saved.get_expeditions_last_collected_at(), NOW + 8 * HOUR)
	_main.collect_expeditions()
	assert_eq(_main.player.get_currency("gold"), 160)


func test_back_on_the_panel_collects() -> void:
	_write_save()
	_now = NOW + 8 * HOUR
	await _open()
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_main.get_expedition_popup().visible)
	assert_eq(_main.player.get_currency("gold"), 160)
	assert_eq(_quits, 0)


func test_resuming_the_app_offers_the_new_gains() -> void:
	_write_save()
	await _open()
	assert_false(_main.get_expedition_popup().visible)
	_now = NOW + 2 * HOUR
	_main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_true(_main.get_expedition_popup().visible)


func test_under_two_minutes_away_no_panel_opens_by_itself() -> void:
	_write_save()
	await _open()
	_now = NOW + 119
	_main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_false(_main.get_expedition_popup().visible)


func test_a_new_player_sees_no_panel() -> void:
	await _open()
	assert_false(_main.get_expedition_popup().visible)
	assert_true(_main.is_home_shown())
	assert_true(FileAccess.file_exists(PATH))


func test_the_collect_button_is_big_and_bottom_center() -> void:
	_write_save()
	_now = NOW + 8 * HOUR
	await _open()
	var rect: Rect2 = _main.get_expedition_popup().get_collect_button().get_global_rect()
	var screen := Rect2(_main.global_position, Vector2(360, 640))
	assert_true(screen.encloses(rect))
	assert_gte(rect.size.y, 48.0)
	assert_almost_eq(rect.get_center().x, screen.get_center().x, 1.0)
	assert_gt(rect.get_center().y, screen.position.y + 640.0 * 0.8)


func test_a_save_from_a_newer_game_blocks_without_overwriting() -> void:
	var file := FileAccess.open_encrypted_with_pass(PATH, FileAccess.WRITE, "test-key")
	file.store_string(JSON.stringify({"version": PlayerState.VERSION + 1}))
	file.close()
	var before := FileAccess.get_file_as_bytes(PATH)
	await _open()
	assert_true(_main.is_update_needed_shown())
	assert_false(_main.is_home_shown())
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_eq(_quits, 1)
	assert_eq(FileAccess.get_file_as_bytes(PATH), before)


func test_a_new_game_starts_with_the_starter_team() -> void:
	await _open()
	_main.show_team_editor()
	assert_eq(_main.get_placement().board.placed_count(), 5)
	assert_eq(_saved_state().get_monster_ids().size(), 5)
	assert_eq(_saved_state().get_team().size(), 5)


func test_a_player_with_monsters_gets_no_starter_team() -> void:
	_write_save()
	await _open()
	assert_eq(_saved_state().get_monster_ids().size(), 2)


func test_a_failed_write_is_shown_to_the_player() -> void:
	_main = load(MAIN).instantiate()
	_main.save = GameSave.new(DIR + "/missing_folder/save.dat", "test-key")
	add_child_autofree(_main)
	assert_true(_main.is_save_warning_shown())
	assert_true(_main.is_home_shown())
