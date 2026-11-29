extends GutTest
## Temporary dev menu (until #19): one button per demo scene, each opens and closes.

var _menu: DevMenu


func before_each() -> void:
	_menu = DevMenu.new()
	_menu.size = Vector2(360, 640)
	add_child_autofree(_menu)


func after_each() -> void:
	_menu.close()


func test_every_existing_demo_scene_has_a_button() -> void:
	for key: String in DevMenu.DEMOS:
		var exists := ResourceLoader.exists(DevMenu.DEMOS[key])
		assert_eq(_menu.get_demo_button(key) != null, exists, key)
		if exists:
			assert_false(_menu.get_demo_button(key).text.begins_with("ui."), key)


func test_every_demo_scene_of_the_project_is_listed() -> void:
	var found: Array[String] = []
	for folder in DirAccess.get_directories_at("res://scenes"):
		for file in DirAccess.get_files_at("res://scenes/%s" % folder):
			if file.ends_with("_demo.tscn") or file == "style_guide.tscn":
				found.append("res://scenes/%s/%s" % [folder, file])
	for path in found:
		assert_has(DevMenu.DEMOS.values(), path)


func test_a_button_opens_its_demo_and_back_closes_it() -> void:
	for key: String in DevMenu.DEMOS:
		var button := _menu.get_demo_button(key)
		if button == null:
			continue
		button.pressed.emit()
		assert_not_null(_menu.get_demo(), key)
		assert_eq(_menu.get_demo().scene_file_path, DevMenu.DEMOS[key])
		assert_false(get_tree().quit_on_go_back, "back closes the demo")
		_menu.get_back_button().pressed.emit()
		assert_null(_menu.get_demo())
		assert_true(get_tree().quit_on_go_back)
		assert_true(button.is_visible_in_tree())


func test_android_back_closes_the_demo() -> void:
	_menu.open("ui.dev.placement")
	_menu.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait_process_frames(2)
	assert_null(_menu.get_demo())


func test_home_screen_has_the_menu_clear_of_the_audio_toggles() -> void:
	var main: Control = load("res://scenes/main.tscn").instantiate()
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(main)
	await wait_process_frames(3)
	var toggles: Control = main.get_node("AudioToggles")
	var title: Control = main.get_node("Title")
	for button: Button in main.get_node("DevMenu").find_children("*", "Button", true, false):
		var rect := button.get_global_rect()
		assert_gte(rect.size.y, 48.0)
		assert_false(rect.intersects(toggles.get_global_rect()), button.text)
		assert_false(rect.intersects(title.get_global_rect()), button.text)
