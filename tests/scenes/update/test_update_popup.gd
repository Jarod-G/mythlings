extends GutTest
## E9-9: the "new version" popup on launch and resume.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const APK_URL := "https://example.test/mythlings.apk"

var _main: Control
var _published := 42
var _opened: Array[String] = []
var _quits := 0


func before_each() -> void:
	_published = 42
	_opened.clear()
	_quits = 0


func _open() -> UpdatePopup:
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.new_game(NOW)
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: _quits += 1
	_main.open_url = func(url: String) -> void: _opened.append(url)
	var transport := func(_method: int, _url: String, _headers: PackedStringArray,
			_body: String) -> Dictionary:
		if _published == 0:
			return {"status": 0, "body": ""}
		return {"status": 200, "body": JSON.stringify({"code": _published,
				"name": "0.1.0-%d" % _published, "apk_url": APK_URL})}
	_main.update_check = UpdateCheck.new(
			{"code": 41, "name": "0.1.0-41", "version_url": "https://example.test/v"}, transport)
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	return _main.get_update_popup()


func _resume() -> void:
	_main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await wait_process_frames(2)


func test_a_newer_build_is_offered_on_launch() -> void:
	var popup := await _open()
	assert_true(popup.visible)
	assert_eq(popup.get_title_text(), "Nouvelle version disponible")
	assert_string_contains(popup.get_version_text(), "0.1.0-42")
	assert_eq(_opened, [] as Array[String], "nothing without a tap")


func test_download_opens_the_apk_address() -> void:
	var popup := await _open()
	popup.get_download_button().pressed.emit()
	assert_eq(_opened, [APK_URL] as Array[String])
	assert_false(popup.visible)


func test_later_is_not_asked_again_until_a_newer_one() -> void:
	var popup := await _open()
	popup.get_later_button().pressed.emit()
	assert_false(popup.visible)
	await _resume()
	assert_false(popup.visible)
	_published = 43
	await _resume()
	assert_true(popup.visible)


func test_back_closes_it_without_leaving() -> void:
	var popup := await _open()
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(popup.visible)
	assert_eq(_quits, 0)


func test_nothing_without_network_or_update() -> void:
	_published = 0
	var popup := await _open()
	assert_false(popup.visible)
	_published = 41
	await _resume()
	assert_false(popup.visible)


func test_it_waits_for_home() -> void:
	_published = 41
	var popup := await _open()
	_main.show_tab("grimoire")
	_published = 42
	await _resume()
	assert_false(popup.visible, "not over another screen")
	_main.show_home()
	assert_true(popup.visible)
