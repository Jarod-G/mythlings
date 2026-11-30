class_name UpdatePopup
extends ColorRect
## "A new version is available" (E9-9, E9-11, test builds only): "Mettre à jour" downloads it in
## the game, then opens the Android installer, first asking for the permission to install apps if
## needed. Without the installer plugin, or when it fails, the address opens in the browser.

## Open this address on the device: the fallback.
signal download_requested(apk_url: String)

enum Step {OFFER, DOWNLOADING, FAILED, PERMISSION, READY}

## Swappable in tests.
var installer := ApkInstaller.new()
var download: ApkDownload
var apk_path := ApkInstaller.apk_path()

var _apk_url := ""
var _code := 0
## The highest code the player has answered, this session.
var _answered := 0
var _step := Step.OFFER
var _bar := ProgressBar.new()
var _status := Label.new()

@onready var _title: Label = %Title
@onready var _version: Label = %Version
@onready var _download_button: Button = %DownloadButton
@onready var _later_button: Button = %LaterButton


func _ready() -> void:
	_title.text = tr("ui.update.title")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bar.custom_minimum_size = Vector2(0, 16)
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	for control: Control in [_status, _bar]:
		_version.add_sibling(control)
		control.get_parent().move_child(control, _version.get_index() + 1)
	if download == null:
		download = ApkDownload.new()
	add_child(download)
	download.finished.connect(_on_downloaded)
	_download_button.pressed.connect(_act)
	_later_button.pressed.connect(dismiss)
	_show_step(Step.OFFER)


func _process(_delta: float) -> void:
	if _step != Step.DOWNLOADING:
		return
	var share := download.progress()
	_bar.value = maxf(share, 0.0)
	_status.text = tr("ui.update.downloading") if share < 0.0 \
			else tr("ui.update.progress") % floori(share * 100.0)


func _notification(what: int) -> void:
	# Back from the system's permission screen: go on without another tap.
	if what == NOTIFICATION_APPLICATION_RESUMED and _step == Step.PERMISSION \
			and visible and installer.can_install():
		_install()


## Keeps `update` ({code, name, apk_url}) to offer. False if it was already answered, or while
## one is on its way.
func prepare(update: Dictionary) -> bool:
	if update.is_empty() or update["code"] <= _answered or _step != Step.OFFER:
		return false
	_code = update["code"]
	_apk_url = update["apk_url"]
	_version.text = tr("ui.update.version") % update["name"]
	return true


## True while there is an offer the player has not answered.
func is_pending() -> bool:
	return _code > _answered


## "Later" or "Cancel": stops a download and does not ask again for this build.
func dismiss() -> void:
	_answered = _code
	download.cancel()
	_show_step(Step.OFFER)
	hide()


func get_step() -> Step:
	return _step


func get_title_text() -> String:
	return _title.text


func get_version_text() -> String:
	return _version.text


func get_status_text() -> String:
	return _status.text if _status.visible else ""


func get_progress_bar() -> ProgressBar:
	return _bar


func get_download_button() -> Button:
	return _download_button


func get_later_button() -> Button:
	return _later_button


## What the main button does at each step.
func _act() -> void:
	match _step:
		Step.OFFER, Step.FAILED:
			if not installer.is_available():
				_fall_back()
				return
			_show_step(Step.DOWNLOADING)
			download.start(_apk_url, apk_path)
		Step.PERMISSION:
			if installer.can_install():
				_install()
			elif not installer.open_settings():
				_fall_back()
		Step.READY:
			_install()


func _on_downloaded(ok: bool) -> void:
	if not ok:
		_show_step(Step.FAILED)
	elif installer.can_install():
		_install()
	else:
		_show_step(Step.PERMISSION)


func _install() -> void:
	if not installer.install(apk_path):
		_fall_back()
		return
	# The player may close the system's window: the button opens it again.
	_show_step(Step.READY)


func _fall_back() -> void:
	var url := _apk_url
	dismiss()
	download_requested.emit(url)


func _show_step(step: Step) -> void:
	_step = step
	set_process(step == Step.DOWNLOADING)
	_bar.visible = step == Step.DOWNLOADING
	_bar.value = 0.0
	_status.visible = step != Step.OFFER
	_status.text = tr({Step.DOWNLOADING: "ui.update.downloading", Step.FAILED: "ui.update.failed",
			Step.PERMISSION: "ui.update.permission", Step.READY: "ui.update.ready"}.get(step, ""))
	_download_button.visible = step != Step.DOWNLOADING
	_download_button.text = tr({Step.FAILED: "ui.update.retry", Step.PERMISSION: "ui.update.allow",
			Step.READY: "ui.update.install"}.get(step, "ui.update.download"))
	_later_button.text = tr("ui.update.cancel" if step == Step.DOWNLOADING else "ui.update.later")
