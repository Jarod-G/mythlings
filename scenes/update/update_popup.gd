class_name UpdatePopup
extends ColorRect
## "A new version is available" (E9-9, test builds only): download it or later.

signal download_requested(apk_url: String)

var _apk_url := ""
var _code := 0
## The highest code the player has answered, this session.
var _answered := 0

@onready var _title: Label = %Title
@onready var _version: Label = %Version
@onready var _download_button: Button = %DownloadButton
@onready var _later_button: Button = %LaterButton


func _ready() -> void:
	_title.text = tr("ui.update.title")
	_download_button.text = tr("ui.update.download")
	_later_button.text = tr("ui.update.later")
	_download_button.pressed.connect(_download)
	_later_button.pressed.connect(dismiss)


## Keeps `update` ({code, name, apk_url}) to offer. False if it was already answered.
func prepare(update: Dictionary) -> bool:
	if update.is_empty() or update["code"] <= _answered:
		return false
	_code = update["code"]
	_apk_url = update["apk_url"]
	_version.text = tr("ui.update.version") % update["name"]
	return true


## True while there is an offer the player has not answered.
func is_pending() -> bool:
	return _code > _answered


func dismiss() -> void:
	_answered = _code
	hide()


func get_title_text() -> String:
	return _title.text


func get_version_text() -> String:
	return _version.text


func get_download_button() -> Button:
	return _download_button


func get_later_button() -> Button:
	return _later_button


func _download() -> void:
	var url := _apk_url
	dismiss()
	download_requested.emit(url)
