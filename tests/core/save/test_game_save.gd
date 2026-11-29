extends GutTest
## E4-1: encrypted, versioned local save.

const DIR := "user://test_save"
const PATH := DIR + "/save.dat"
const KEY := "test-key"
const NOW := 1796083200


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_clear()


func after_all() -> void:
	_clear()
	DirAccess.remove_absolute(DIR)


func _clear() -> void:
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))


func _save() -> GameSave:
	return GameSave.new(PATH, KEY)


func _write_encrypted(path: String, text: String) -> void:
	var file := FileAccess.open_encrypted_with_pass(path, FileAccess.WRITE, KEY)
	file.store_string(text)
	file.close()


func _read_encrypted(path: String) -> Dictionary:
	var file := FileAccess.open_encrypted_with_pass(path, FileAccess.READ, KEY)
	return JSON.parse_string(file.get_as_text())


func _write_raw(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _gold_in(path: String) -> int:
	return int(_read_encrypted(path)["currencies"]["gold"])


func test_first_launch_creates_and_saves_a_new_game() -> void:
	var save := _save()
	var state := save.open(NOW)
	assert_eq(save.status, GameSave.Status.NEW_GAME)
	assert_eq(state.get_created_at(), NOW)
	assert_true(FileAccess.file_exists(PATH))
	assert_eq(int(_read_encrypted(PATH)["version"]), PlayerState.VERSION)


func test_file_is_encrypted() -> void:
	_save().open(NOW)
	var bytes := FileAccess.get_file_as_bytes(PATH)
	assert_eq(bytes.slice(0, 4).get_string_from_ascii(), "GDEC")
	assert_eq(bytes.hex_encode().find("currencies".to_utf8_buffer().hex_encode()), -1)


func test_every_change_is_saved() -> void:
	var save := _save()
	var state := save.open(NOW)
	state.add_currency("gold", 50, NOW + 1)
	assert_eq(_gold_in(PATH), 50)
	state.spend_currency("gold", 20, NOW + 2)
	assert_eq(_gold_in(PATH), 30)
	state.mark_expeditions_collected(NOW + 3)
	assert_eq(int(_read_encrypted(PATH)["expeditions"]["last_collected_at"]), NOW + 3)


func test_reopening_gives_the_same_state() -> void:
	var first_save := _save()
	var first := first_save.open(NOW)
	first.add_currency("gold", 75, NOW + 1)
	first.add_fragments("ember_fox", 3, NOW + 2)
	var save := _save()
	var again := save.open(NOW + 100)
	assert_eq(save.status, GameSave.Status.LOADED)
	assert_eq(again.to_dict(), first.to_dict())


func test_a_loaded_state_keeps_saving() -> void:
	_save().open(NOW)
	var save := _save()
	var state := save.open(NOW + 1)
	state.add_currency("gold", 9, NOW + 2)
	assert_eq(_gold_in(PATH), 9)


func test_previous_save_is_kept_as_backup() -> void:
	var save := _save()
	var state := save.open(NOW)
	state.add_currency("gold", 10, NOW + 1)
	state.add_currency("gold", 10, NOW + 2)
	assert_eq(_gold_in(PATH), 20)
	assert_eq(_gold_in(save.backup_path()), 10)
	assert_false(FileAccess.file_exists(save.temp_path()), "no temporary file left")


func test_missing_save_uses_the_backup() -> void:
	var save := _save()
	var state := save.open(NOW)
	state.add_currency("gold", 10, NOW + 1)
	state.add_currency("gold", 10, NOW + 2)
	DirAccess.remove_absolute(PATH)
	var again := _save()
	assert_eq(again.open(NOW + 3).get_currency("gold"), 10)
	assert_eq(again.status, GameSave.Status.RECOVERED)


func test_interrupted_write_uses_the_temporary_file() -> void:
	var save := _save()
	var state := save.open(NOW)
	state.add_currency("gold", 10, NOW + 1)
	state.add_currency("gold", 10, NOW + 2)
	# Killed between the two renames: the newest state is still in the temporary file.
	DirAccess.rename_absolute(PATH, save.temp_path())
	var again := _save()
	assert_eq(again.open(NOW + 3).get_currency("gold"), 20)
	assert_eq(again.status, GameSave.Status.RECOVERED)
	assert_eq(_gold_in(PATH), 20)


func test_corrupted_save_uses_the_backup_and_is_set_aside() -> void:
	var save := _save()
	var state := save.open(NOW)
	state.add_currency("gold", 10, NOW + 1)
	state.add_currency("gold", 10, NOW + 2)
	_write_raw(PATH, "not a save")
	var again := _save()
	var recovered := again.open(NOW + 3)
	assert_eq(again.status, GameSave.Status.RECOVERED)
	assert_eq(recovered.get_currency("gold"), 10)
	assert_eq(FileAccess.get_file_as_string(again.corrupt_path()), "not a save")
	assert_eq(_gold_in(PATH), 10, "the recovered state is written back")
	recovered.add_currency("gold", 1, NOW + 4)
	assert_eq(_gold_in(again.backup_path()), 10, "the bad file never becomes the backup")


func test_everything_corrupted_starts_a_new_game() -> void:
	_write_raw(PATH, "junk")
	_write_raw(PATH + ".bak", "")
	var save := _save()
	var state := save.open(NOW)
	assert_eq(save.status, GameSave.Status.RESET)
	assert_eq(state.get_currency("gold"), 0)
	assert_eq(FileAccess.get_file_as_string(save.corrupt_path()), "junk")
	assert_eq(int(_read_encrypted(PATH)["version"]), PlayerState.VERSION)
	assert_false(save.errors.is_empty())


func test_damaged_encrypted_file_does_not_crash() -> void:
	var save := _save()
	save.open(NOW)
	var bytes := FileAccess.get_file_as_bytes(PATH)
	# Past the header (magic, hash, length, IV), inside the encrypted text.
	bytes[60] = bytes[60] ^ 0xff
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	var again := _save()
	assert_not_null(again.open(NOW + 1))
	assert_eq(again.status, GameSave.Status.RESET)
	assert_engine_error_count(1)


func test_valid_encryption_with_bad_content_is_rejected() -> void:
	for text: String in [" ", "{", "[1, 2]", "{\"version\": 1}", "{\"version\": \"1\"}"]:
		_clear()
		_write_encrypted(PATH, text)
		var save := _save()
		assert_not_null(save.open(NOW), text)
		assert_eq(save.status, GameSave.Status.RESET, text)


func test_newer_save_is_refused_and_never_overwritten() -> void:
	_write_encrypted(PATH, JSON.stringify({"version": PlayerState.VERSION + 1}))
	var before := FileAccess.get_file_as_bytes(PATH)
	var save := _save()
	assert_null(save.open(NOW))
	assert_eq(save.status, GameSave.Status.NEWER_VERSION)
	assert_false(save.write())
	assert_eq(FileAccess.get_file_as_bytes(PATH), before)


func test_newer_backup_is_not_overwritten_either() -> void:
	_write_raw(PATH, "junk")
	_write_encrypted(PATH + ".bak", JSON.stringify({"version": PlayerState.VERSION + 1}))
	var save := _save()
	assert_null(save.open(NOW))
	assert_eq(save.status, GameSave.Status.NEWER_VERSION)
	assert_eq(FileAccess.get_file_as_string(PATH), "junk")


## Frozen version 1 save: it must keep loading, migrated, after every future version bump.
func test_version_1_save_loads_at_the_current_version() -> void:
	_write_encrypted(PATH, FileAccess.get_file_as_string("res://tests/fixtures/save/v1_state.json"))
	var save := _save()
	var state := save.open(NOW)
	assert_eq(save.status, GameSave.Status.LOADED)
	assert_eq(state.get_version(), PlayerState.VERSION)
	assert_eq(state.get_currency("gold"), 1250)
	assert_eq(state.get_monster("ember_fox")["level"], 12)
	assert_eq(typeof(state.get_monster("ember_fox")["level"]), TYPE_INT)


func test_a_batch_is_written_once_at_its_end() -> void:
	var save := _save()
	var state := save.open(NOW)
	var seen: Array[int] = []
	save.batch(func() -> void:
		state.add_currency("gold", 10, NOW + 1)
		seen.append(_gold_in(PATH))
		state.add_currency("gold", 5, NOW + 2)
		seen.append(_gold_in(PATH)))
	assert_eq(seen, [0, 0] as Array[int], "nothing written inside the batch")
	assert_eq(_gold_in(PATH), 15)
	assert_eq(_gold_in(save.backup_path()), 0, "one write for the whole batch")
	state.add_currency("gold", 1, NOW + 3)
	assert_eq(_gold_in(PATH), 16, "changes are saved one by one again")


func test_a_batch_without_changes_writes_nothing() -> void:
	var save := _save()
	save.open(NOW)
	save.batch(func() -> void: pass)
	assert_false(FileAccess.file_exists(save.backup_path()))


func test_failed_write_is_reported() -> void:
	var save := GameSave.new(DIR + "/missing_folder/save.dat", KEY)
	watch_signals(save)
	var state := save.open(NOW)
	assert_not_null(state, "the game can still be played")
	assert_signal_emitted(save, "save_failed")
	assert_false(save.write())
