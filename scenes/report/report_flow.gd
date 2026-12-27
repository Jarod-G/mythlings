class_name ReportFlow
extends Control
## Between the settings or the pause menu and `ProblemReport` (#908): the picture is taken before
## the menu opens, then sent with what the player wrote.

var reports: ProblemReport
## Set by `main.gd`: the player's own texts to cover, the id of the screen and the C6 state.
var words: Callable
var screen_id: Callable
var state: Callable
var game_version := ""

var _popup := ReportPopup.new()
var _picture := ""
var _screen := ""
## The form on screen, so that a late answer does not replace a new one.
var _form := 0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func _ready() -> void:
	add_child(_popup)
	_popup.send_requested.connect(_send)


## Called as a menu is about to open: the last frame drawn is still the screen without it.
func snap() -> void:
	if reports == null:
		return
	_picture = ReportCapture.take(get_viewport(), words.call())
	_screen = screen_id.call()


func open() -> void:
	if reports == null:
		return
	var device := game_version
	if not ReportCapture.android_version().is_empty():
		device += ", Android " + ReportCapture.android_version()
	_form += 1
	move_to_front()
	_popup.open(_picture, device, reports.can_write())


## False when there was nothing to close.
func close() -> bool:
	if not _popup.visible:
		return false
	_popup.close()
	return true


func get_popup() -> ReportPopup:
	return _popup


func _send(message: String, with_picture: bool, with_device: bool) -> void:
	_popup.show_outcome("sending")
	var form := _form
	var outcome: String = await reports.submit(message, _screen, state.call(),
			_picture if with_picture else "",
			ReportCapture.android_version() if with_device else "",
			ReportCapture.device_model() if with_device else "")
	if form == _form and _popup.visible and outcome != "":
		_popup.show_outcome(outcome)
