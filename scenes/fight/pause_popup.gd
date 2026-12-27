class_name PausePopup
extends ColorRect
## The pause menu over a fight (E10-28): resume, restart the replay, or quit. Quitting a fight that
## took an attempt asks once more. Display only.

signal resume_requested
signal restart_requested
signal quit_requested
signal report_requested

const DIM := Color(0, 0, 0, 0.7)
const BUTTON_SIZE := Vector2(224, 56)

## Quitting asks for a confirmation (the Echo and the Titan, whose attempt is spent).
var confirm_quit := false
var _report_shown := false

var _title := Label.new()
var _message := Label.new()
var _resume := _make_button("ui.pause.resume", &"PrimaryButton")
var _restart := _make_button("ui.pause.restart", &"")
var _quit := _make_button("ui.pause.quit", &"DangerButton")
var _confirm := _make_button("ui.pause.quit", &"DangerButton")
var _stay := _make_button("ui.pause.stay", &"")
var _report := _make_button("ui.report.button", &"")


func _init() -> void:
	color = DIM
	visible = false
	set_anchors_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OrnatePanel"
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	_title.theme_type_variation = &"TitleLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size.x = BUTTON_SIZE.x
	for child: Control in [_title, _message, _resume, _restart, _quit, _confirm, _stay, _report]:
		layout.add_child(child)
	panel.add_child(layout)
	center.add_child(panel)
	add_child(center)
	_resume.pressed.connect(func() -> void: resume_requested.emit())
	_restart.pressed.connect(func() -> void: restart_requested.emit())
	_quit.pressed.connect(_on_quit)
	_confirm.pressed.connect(func() -> void: quit_requested.emit())
	_stay.pressed.connect(_show_step.bind(false))
	_report.hide()
	_report.pressed.connect(func() -> void: report_requested.emit())
	# Last: under « Quitter », out of the thumb's way.
	layout.move_child(_report, -1)


func _ready() -> void:
	_title.text = tr("ui.pause.title")
	_message.text = tr("ui.pause.confirm")
	for button: Button in [_resume, _restart, _quit, _confirm, _stay, _report]:
		button.text = tr(button.get_meta(&"key"))


func open() -> void:
	_show_step(false)
	show()


## Problem reports need a server (#908).
func set_report_shown(shown: bool) -> void:
	_report_shown = shown
	_report.visible = shown and not is_confirming()


func get_report_button() -> Button:
	return _report


## One step back: out of the confirmation, else out of the pause.
func back() -> void:
	if is_confirming():
		_show_step(false)
	else:
		resume_requested.emit()


func is_confirming() -> bool:
	return _confirm.visible


func get_resume_button() -> Button:
	return _resume


func get_restart_button() -> Button:
	return _restart


func get_quit_button() -> Button:
	return _quit


func get_confirm_button() -> Button:
	return _confirm


func get_stay_button() -> Button:
	return _stay


func _on_quit() -> void:
	if confirm_quit:
		_show_step(true)
	else:
		quit_requested.emit()


func _show_step(confirming: bool) -> void:
	for control: Control in [_resume, _restart, _quit]:
		control.visible = not confirming
	for control: Control in [_message, _confirm, _stay]:
		control.visible = confirming
	_report.visible = _report_shown and not confirming


static func _make_button(key: String, variation: StringName) -> Button:
	var button := Button.new()
	button.set_meta(&"key", key)
	button.theme_type_variation = variation
	button.custom_minimum_size = BUTTON_SIZE
	return button
