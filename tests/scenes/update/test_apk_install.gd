extends GutTest
## E9-11: download, permission and install from the update popup.

const SCENE := "res://scenes/update/update_popup.tscn"
const APK_URL := "https://example.test/mythlings.apk"
const PATH := "user://test_apk/update.apk"


class FakePlugin:
	extends RefCounted
	var allowed := true
	var works := true
	var settings_opened := 0
	var installed: Array[String] = []

	func canInstall() -> bool:
		return allowed

	func openInstallSettings() -> bool:
		settings_opened += 1
		return works

	func install(path: String) -> bool:
		installed.append(path)
		return works


class FakeDownload:
	extends ApkDownload
	var urls: Array[String] = []
	var cancelled := 0
	var share := -1.0

	func start(url: String, _path: String) -> void:
		urls.append(url)

	func cancel() -> void:
		cancelled += 1

	func progress() -> float:
		return share


var _popup: UpdatePopup
var _plugin: FakePlugin
var _download: FakeDownload


func before_each() -> void:
	_plugin = FakePlugin.new()
	_download = FakeDownload.new()
	_popup = load(SCENE).instantiate()
	_popup.installer = ApkInstaller.new(_plugin)
	_popup.download = _download
	_popup.apk_path = PATH
	add_child_autofree(_popup)
	watch_signals(_popup)
	_popup.prepare({"code": 42, "name": "0.1.0-42", "apk_url": APK_URL})
	_popup.show()


func _tap() -> void:
	_popup.get_download_button().pressed.emit()


func test_the_button_downloads_in_the_game_with_its_progress() -> void:
	_tap()
	assert_eq(_download.urls, [APK_URL] as Array[String])
	assert_true(_popup.get_progress_bar().visible)
	assert_false(_popup.get_download_button().visible)
	assert_eq(_popup.get_later_button().text, "Annuler")
	_download.share = 0.426
	await wait_process_frames(2)
	assert_string_contains(_popup.get_status_text(), "42 %")
	assert_signal_not_emitted(_popup, "download_requested")


func test_a_finished_download_opens_the_installer() -> void:
	_tap()
	_download.finished.emit(true)
	assert_eq(_plugin.installed, [PATH] as Array[String])
	assert_eq(_popup.get_step(), UpdatePopup.Step.READY)
	_tap()
	assert_eq(_plugin.installed.size(), 2, "the window can be opened again")


func test_cancel_stops_the_download() -> void:
	_tap()
	_popup.get_later_button().pressed.emit()
	assert_gt(_download.cancelled, 0)
	assert_false(_popup.visible)


func test_a_new_check_does_not_disturb_a_download() -> void:
	_tap()
	assert_false(_popup.prepare({"code": 43, "name": "0.1.0-43", "apk_url": APK_URL}))
	assert_eq(_popup.get_step(), UpdatePopup.Step.DOWNLOADING)


func test_a_failure_can_be_retried() -> void:
	_tap()
	_download.finished.emit(false)
	assert_eq(_popup.get_status_text(), tr("ui.update.failed"))
	assert_eq(_popup.get_download_button().text, "Réessayer")
	_tap()
	assert_eq(_download.urls.size(), 2)


func test_the_permission_is_asked_once_then_the_install_goes_on() -> void:
	_plugin.allowed = false
	_tap()
	_download.finished.emit(true)
	assert_eq(_popup.get_step(), UpdatePopup.Step.PERMISSION)
	_tap()
	assert_eq(_plugin.settings_opened, 1)
	_popup.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_eq(_plugin.installed.size(), 0, "still refused")
	_plugin.allowed = true
	_popup.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_eq(_plugin.installed, [PATH] as Array[String])


func test_a_failing_plugin_falls_back_to_the_browser() -> void:
	_plugin.works = false
	_tap()
	_download.finished.emit(true)
	assert_signal_emitted_with_parameters(_popup, "download_requested", [APK_URL])
	assert_false(_popup.visible)


## Without a network the real download fails, or stalls, leaving nothing behind.
func test_an_unreachable_address_fails_cleanly() -> void:
	var download := ApkDownload.new()
	download.stall_seconds = 0.5
	add_child_autofree(download)
	watch_signals(download)
	download.start("http://127.0.0.1:9/none.apk", PATH)
	await wait_for_signal(download.finished, 10.0)
	assert_signal_emitted_with_parameters(download, "finished", [false])
	assert_false(FileAccess.file_exists(PATH))
	assert_false(FileAccess.file_exists(PATH + ApkDownload.PARTIAL))
