extends GutTest
## E9-30: the forced update at launch and on resume.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const APK_URL := "https://example.test/mythlings.apk"
const PCK_URL := "https://example.test/mythlings.pck"
const DIR := "user://test_gate"
const ENGINE := "4.7.2-abc"


class FakeDownload:
	extends ApkDownload

	var urls: Array[String] = []
	var paths: Array[String] = []

	func start(url: String, path: String) -> void:
		urls.append(url)
		paths.append(path)

	func cancel() -> void:
		pass


var _main: Control
var _published := 42
var _engine := ENGINE
var _opened: Array[String] = []
var _quits := 0
var _restarts := 0
var _time := NOW
var _download: FakeDownload


func before_each() -> void:
	PackStore.new(DIR).clear()
	DirAccess.remove_absolute(DIR.path_join(PackStore.CHECKED))
	_published = 42
	_engine = ENGINE
	_opened.clear()
	_quits = 0
	_restarts = 0
	_time = NOW


func after_all() -> void:
	before_each()
	DirAccess.remove_absolute(DIR)


func _open() -> UpdatePopup:
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.new_game(NOW)
	_main.clock = func() -> int: return NOW
	_main.unix_time = func() -> int: return _time
	_main.quit_app = func() -> void: _quits += 1
	_main.restart_app = func() -> void: _restarts += 1
	_main.open_url = func(url: String) -> void: _opened.append(url)
	var transport := func(_method: int, _url: String, _headers: PackedStringArray,
			_body: String) -> Dictionary:
		if _published == 0:
			return {"status": 0, "body": ""}
		return {"status": 200, "body": JSON.stringify({"code": _published,
				"name": "0.1.0-%d" % _published, "engine": _engine, "apk_url": APK_URL,
				"pck_url": PCK_URL, "pck_sha256": _pack_hash()})}
	_main.update_check = UpdateCheck.new({"code": 41, "name": "0.1.0-41",
			"version_url": "https://example.test/v", "engine": ENGINE}, transport)
	var popup: UpdatePopup = _main.get_update_popup()
	_download = FakeDownload.new()
	popup.download = _download
	popup.pack_store = PackStore.new(DIR)
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	return popup


func _pack_hash() -> String:
	return "pack".sha256_text()


## What the download leaves behind.
func _finish_pack(content: String = "pack") -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var file := FileAccess.open(_download.paths.back(), FileAccess.WRITE)
	file.store_string(content)
	file.close()
	_download.finished.emit(true)


func _resume() -> void:
	_main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await wait_process_frames(2)


func test_the_latest_build_plays() -> void:
	_published = 41
	var popup := await _open()
	assert_false(popup.visible)
	assert_false(_main.is_offline_banner_shown())


func test_new_content_downloads_alone_and_restarts() -> void:
	var popup := await _open()
	assert_true(popup.visible)
	assert_eq(popup.get_title_text(), "Mise à jour")
	assert_string_contains(popup.get_version_text(), "0.1.0-42")
	assert_eq(_download.urls, [PCK_URL] as Array[String], "without a tap")
	_finish_pack()
	assert_eq(_restarts, 1)
	assert_eq(popup.pack_store.installed_code(), 42)
	await _resume()
	assert_true(popup.visible, "no way past it")


func test_a_damaged_pack_is_fetched_again() -> void:
	var popup := await _open()
	_finish_pack("broken")
	assert_eq(popup.get_step(), UpdatePopup.Step.FAILED)
	assert_eq(_restarts, 0)
	popup.get_action_button().pressed.emit()
	assert_eq(_download.urls.size(), 2)


func test_another_engine_takes_the_apk() -> void:
	_engine = "4.8.0-def"
	await _open()
	# No installer plugin on a computer: the browser.
	assert_eq(_opened, [APK_URL] as Array[String])
	assert_true(_main.get_update_popup().visible)


func test_back_leaves_the_app() -> void:
	var popup := await _open()
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(popup.visible)
	assert_eq(_quits, 1)


func test_no_connection_blocks_until_it_comes_back() -> void:
	_published = 0
	var popup := await _open()
	assert_true(popup.visible)
	assert_eq(popup.get_title_text(), "Pas de connexion")
	_published = 41
	popup.get_action_button().pressed.emit()
	await wait_process_frames(2)
	assert_false(popup.visible)


func test_a_day_of_play_without_a_connection() -> void:
	_published = 41
	var popup := await _open()
	_published = 0
	_time += 3600
	await _resume()
	assert_false(popup.visible)
	assert_true(_main.is_offline_banner_shown())
	_time += UpdateGate.OFFLINE_SECONDS
	await _resume()
	assert_true(popup.visible)
	assert_eq(popup.get_step(), UpdatePopup.Step.OFFLINE)


## #667: a later success of any server request proves the phone is online.
func test_a_later_success_hides_the_offline_banner() -> void:
	_published = 41
	await _open()
	_published = 0
	await _resume()
	assert_true(_main.is_offline_banner_shown())
	var send: Callable = _main.watch_requests(func(_m: int, _u: String, _h: PackedStringArray,
			_b: String) -> Dictionary: return {"status": 200, "body": ""})
	await send.call(HTTPClient.METHOD_GET, "u", PackedStringArray(), "")
	assert_false(_main.is_offline_banner_shown())
