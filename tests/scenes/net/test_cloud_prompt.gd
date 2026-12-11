extends GutTest
## E14-10: the prompt for a cloud save this phone does not know, in the game.

const DIR := "user://test_cloud_prompt"
const URL := "http://server.test"

var _row := {}
var _reloads := 0


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
	_row = {"data": PlayerState.new_game(0).to_dict(), "updated_at": "2026-12-11T10:00:00+00:00"}
	_reloads = 0


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _transport(method: int, url: String, _headers: PackedStringArray, _body: String) -> Dictionary:
	if url.contains("/auth/v1/"):
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 999999999, "user": {"id": "user-1"}})}
	if url.contains("/rest/v1/saves") and method == HTTPClient.METHOD_GET:
		return {"status": 200, "body": JSON.stringify([_row])}
	return {"status": 201, "body": ""}


func _main() -> Control:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	main.save = GameSave.new(DIR + "/save.dat")
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/session.json")
	main.cloud = CloudSave.new(URL, "anon-key", account, _transport,
			func() -> Dictionary: return main.player.to_dict(), "test", DIR + "/cloud.json")
	main.reload_game = func() -> void: _reloads += 1
	add_child_autofree(main)
	return main


func test_loading_writes_the_server_copy_on_the_phone() -> void:
	var main := _main()
	main.collect_expeditions()
	main.show_home()
	var popup: CloudPopup = main.get_cloud_popup()
	assert_true(popup.visible)
	assert_string_contains(popup.get_text(), "0 Mythlings")
	popup.get_button(0).pressed.emit()
	assert_eq(_reloads, 1)
	assert_eq(GameSave.new(DIR + "/save.dat").open(0).get_monster_ids().size(), 0)
	assert_true(main.cloud.conflict().is_empty())


func test_back_closes_without_a_choice_and_keeping_answers_it() -> void:
	var main := _main()
	main.collect_expeditions()
	main.show_home()
	main.go_back()
	assert_false(main.get_cloud_popup().visible)
	assert_false(main.cloud.conflict().is_empty())
	main.get_cloud_popup().get_button(1).pressed.emit()
	assert_true(main.cloud.conflict().is_empty())
	assert_eq(_reloads, 0)
