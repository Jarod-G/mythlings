class_name UpdatePopup
extends GamePopup
## The forced update (E9-30, test builds only), a screen the game cannot be played past: it checks,
## downloads on its own what is newer (a content pack, then a restart; or an APK, then the Android
## installer), and says when there is no connection. Without the installer plugin, or when it
## fails, the APK address opens in the browser.

## Open this address on the device: the fallback.
signal download_requested(apk_url: String)
## "Réessayer" without a connection.
signal retry_requested
## A content pack is in place: the game is to start again.
signal restart_requested

enum Step {CHECKING, OFFLINE, DOWNLOADING, FAILED, PERMISSION, READY, BROWSER, RESTARTING}

const PACK_DOWNLOAD := "download.pck"

## Swappable in tests.
var installer := ApkInstaller.new()
var download: ApkDownload
var apk_path := ApkInstaller.apk_path()
var pack_store := PackStore.new()

var _update := {}
## UpdateGate.PCK or UpdateGate.APK.
var _kind := ""
var _step := Step.CHECKING
var _bar := ProgressBar.new()
var _status := GamePopup.make_line()
var _version := GamePopup.make_line()
var _button: Button


func _init() -> void:
	super(Place.CENTER)
	_bar.custom_minimum_size = Vector2(0, 16)
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.show_percentage = false
	for control: Control in [_version, _bar, _status]:
		add_content(control)
	_button = add_button("", true)


func _ready() -> void:
	if download == null:
		download = ApkDownload.new()
	add_child(download)
	download.finished.connect(_on_downloaded)
	_button.pressed.connect(_act)
	_show_step(Step.CHECKING)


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


## While the first answer is awaited.
func show_checking() -> void:
	_show_step(Step.CHECKING)
	_open()


## No answer, and this build may not be played without one.
func block_offline() -> void:
	if is_updating():
		return
	_show_step(Step.OFFLINE)
	_open()


## The game may be played. An update on its way stays.
func release() -> void:
	if not is_updating():
		hide()


## True once a newer build is being fetched or installed.
func is_updating() -> bool:
	return visible and _step != Step.CHECKING and _step != Step.OFFLINE


## Fetches the published `update` (version.json) by `kind`, UpdateGate.PCK or APK, at once.
func require(update: Dictionary, kind: String) -> void:
	if is_updating():
		return
	_update = update
	# A pack of this build is already there and did not make the game current: take the APK.
	_kind = UpdateGate.APK if kind == UpdateGate.PCK \
			and pack_store.installed_code() == int(update["code"]) else kind
	_version.text = tr("ui.update.version") % str(update.get("name", update["code"]))
	_open()
	_start()


func get_step() -> Step:
	return _step


func get_version_text() -> String:
	return _version.text if _version.visible else ""


func get_status_text() -> String:
	return _status.text


func get_progress_bar() -> ProgressBar:
	return _bar


func get_action_button() -> Button:
	return _button


func _open() -> void:
	move_to_front()
	show()


func _start() -> void:
	if _kind == UpdateGate.APK and not installer.is_available():
		_fall_back()
		return
	_show_step(Step.DOWNLOADING)
	if _kind == UpdateGate.PCK:
		download.start(_update["pck_url"], pack_store.path(PACK_DOWNLOAD))
	else:
		download.start(_update["apk_url"], apk_path)


## What the button does at each step.
func _act() -> void:
	match _step:
		Step.OFFLINE:
			_show_step(Step.CHECKING)
			retry_requested.emit()
		Step.FAILED:
			_start()
		Step.PERMISSION:
			if installer.can_install():
				_install()
			elif not installer.open_settings():
				_fall_back()
		Step.READY:
			_install()
		Step.BROWSER:
			download_requested.emit(_update["apk_url"])


func _on_downloaded(ok: bool) -> void:
	if not ok:
		_show_step(Step.FAILED)
	elif _kind == UpdateGate.PCK:
		_apply_pack()
	elif installer.can_install():
		_install()
	else:
		_show_step(Step.PERMISSION)


## A pack with the wrong hash is thrown away, and can be fetched again.
func _apply_pack() -> void:
	var meta := {"code": int(_update["code"]), "engine": _update["engine"],
			"sha256": _update["pck_sha256"]}
	if not pack_store.install(pack_store.path(PACK_DOWNLOAD), meta):
		_show_step(Step.FAILED)
		return
	_show_step(Step.RESTARTING)
	restart_requested.emit()


func _install() -> void:
	if not installer.install(apk_path):
		_fall_back()
		return
	# The player may close the system's window: the button opens it again.
	_show_step(Step.READY)


func _fall_back() -> void:
	_show_step(Step.BROWSER)
	download_requested.emit(_update["apk_url"])


func _show_step(step: Step) -> void:
	_step = step
	set_process(step == Step.DOWNLOADING)
	set_title(tr("ui.update.offline_title" if step == Step.OFFLINE else "ui.update.title"))
	_version.visible = step != Step.CHECKING and step != Step.OFFLINE
	_bar.visible = step == Step.DOWNLOADING
	_bar.value = 0.0
	_status.text = tr({Step.CHECKING: "ui.update.checking", Step.OFFLINE: "ui.update.offline",
			Step.DOWNLOADING: "ui.update.downloading", Step.FAILED: "ui.update.failed",
			Step.PERMISSION: "ui.update.permission", Step.READY: "ui.update.ready",
			Step.BROWSER: "ui.update.browser", Step.RESTARTING: "ui.update.restarting"}[step])
	_button.visible = not step in [Step.CHECKING, Step.DOWNLOADING, Step.RESTARTING]
	_button.text = tr({Step.OFFLINE: "ui.update.retry", Step.FAILED: "ui.update.retry",
			Step.PERMISSION: "ui.update.allow", Step.READY: "ui.update.install"}.get(step,
			"ui.update.download"))
