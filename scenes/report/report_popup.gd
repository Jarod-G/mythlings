class_name ReportPopup
extends ColorRect
## « Signaler un problème » (#908): the picture of the screen the player was on, the text, send or
## cancel. Display only: `ReportFlow` sends.

signal send_requested(message: String, with_picture: bool, with_device: bool)
signal closed

const PREVIEW_SIZE := Vector2(108, 192)
const TEXT_HEIGHT := 112.0
const MARGIN := 8
const BUTTON_HEIGHT := 48

var _heading := Label.new()
var _head_row := HBoxContainer.new()
var _preview := TextureRect.new()
var _attach := CheckButton.new()
var _device := CheckButton.new()
var _question := Label.new()
var _text := TextEdit.new()
var _privacy := Label.new()
var _status := Label.new()
var _cancel := Button.new()
var _send := Button.new()
var _sending := false


func _init() -> void:
	color = ScreenBanner.BACKGROUND
	visible = false
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"OrnatePanel"
	panel.set_anchors_and_offsets_preset(PRESET_TOP_WIDE, PRESET_MODE_MINSIZE, MARGIN)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_heading.theme_type_variation = &"TitleLabel"
	_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_heading)
	_head_row.add_theme_constant_override("separation", 8)
	_preview.custom_minimum_size = PREVIEW_SIZE
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_head_row.add_child(_preview)
	var choices := VBoxContainer.new()
	choices.size_flags_horizontal = SIZE_EXPAND_FILL
	for button: CheckButton in [_attach, _device]:
		SettingsCard.dress_switch(button)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		choices.add_child(button)
	_head_row.add_child(choices)
	column.add_child(_head_row)
	column.add_child(_question)
	_text.custom_minimum_size.y = TEXT_HEIGHT
	_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	column.add_child(_text)
	for label: Label in [_privacy, _status]:
		label.theme_type_variation = &"SmallLabel"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(label)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	_send.theme_type_variation = &"PrimaryButton"
	for button: Button in [_cancel, _send]:
		button.custom_minimum_size.y = BUTTON_HEIGHT
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		buttons.add_child(button)
	column.add_child(buttons)
	panel.add_child(column)
	add_child(panel)
	_text.text_changed.connect(_on_text_changed)
	# The keyboard covers the bottom: the picture makes room for the text while typing.
	_text.focus_entered.connect(func() -> void: _head_row.hide())
	_text.focus_exited.connect(func() -> void: _head_row.visible = _text.visible)
	_cancel.pressed.connect(close)
	_send.pressed.connect(_on_send)


func _ready() -> void:
	_heading.text = tr("ui.report.title")
	_question.text = tr("ui.report.question")
	_text.placeholder_text = tr("ui.report.placeholder")
	_privacy.text = tr("ui.report.privacy")
	_send.text = tr("ui.report.send")


## `picture` is the base64 JPEG taken before any menu, "" without one; `device` is the line shown
## under « Version et téléphone ».
func open(picture: String, device: String, can_write: bool) -> void:
	_sending = false
	_text.text = ""
	var image := Image.new()
	var shown := not picture.is_empty() \
			and image.load_jpg_from_buffer(Marshalls.base64_to_raw(picture)) == OK
	_preview.texture = ImageTexture.create_from_image(image) if shown else null
	_preview.visible = shown
	_attach.visible = shown
	_attach.button_pressed = shown
	_attach.text = tr("ui.report.attach")
	_device.button_pressed = true
	_device.text = tr("ui.report.device") + "\n" + device
	_show_form(true)
	_status.text = "" if can_write else tr("ui.report.full")
	_status.visible = not can_write
	_text.editable = can_write
	_cancel.text = tr("ui.report.cancel")
	_send.disabled = true
	show()


## The answer of the server, or the wait for it: the form gives way to one line.
func show_outcome(outcome: String) -> void:
	_sending = false
	_show_form(false)
	_status.text = tr("ui.report.outcome." + outcome)
	_status.show()
	_cancel.text = tr("ui.report.close")


func close() -> void:
	if not visible:
		return
	_text.release_focus()
	hide()
	closed.emit()


func get_text_edit() -> TextEdit:
	return _text


func get_send_button() -> Button:
	return _send


func get_cancel_button() -> Button:
	return _cancel


func get_attach_button() -> CheckButton:
	return _attach


func get_status_text() -> String:
	return _status.text


func _show_form(shown: bool) -> void:
	for control: Control in [_head_row, _question, _text, _privacy, _send]:
		control.visible = shown


func _on_text_changed() -> void:
	if _text.text.length() > ProblemReport.MESSAGE_MAX:
		var line := _text.get_caret_line()
		var column := _text.get_caret_column()
		_text.text = _text.text.left(ProblemReport.MESSAGE_MAX)
		_text.set_caret_line(line)
		_text.set_caret_column(column)
	_send.disabled = _sending or not _text.editable or _text.text.strip_edges().is_empty()


func _on_send() -> void:
	_sending = true
	_send.disabled = true
	send_requested.emit(_text.text, _attach.visible and _attach.button_pressed, _device.button_pressed)
