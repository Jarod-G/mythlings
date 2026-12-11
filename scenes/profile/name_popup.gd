class_name NamePopup
extends GamePopup
## Choosing the name shown on leaderboards (E6-12), from the settings or offered after the first
## campaign win. Display only: rules and storage are the `PlayerProfile`'s.

signal name_chosen

var _profile: PlayerProfile

var _info := GamePopup.make_line(&"SmallLabel")
var _name := LineEdit.new()
var _error := GamePopup.make_line(&"SmallLabel")
var _confirm_button: Button
var _later_button: Button


func _init() -> void:
	super(Place.TOP)
	_name.custom_minimum_size = Vector2(0, 48)
	_name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.max_length = 24
	for control: Control in [_info, _name, _error]:
		add_content(control)
	_confirm_button = add_button("", true)
	_later_button = add_button("")


func _ready() -> void:
	set_title(tr("ui.name.title"))
	_info.text = tr("ui.name.info")
	_confirm_button.text = tr("ui.name.confirm")
	_later_button.text = tr("ui.name.later")
	_confirm_button.pressed.connect(confirm)
	_name.text_submitted.connect(func(_text: String) -> void: confirm())
	_later_button.pressed.connect(close)


## Shows the current name of `profile`, with the error `error` (a `ui.name.error_*` suffix) if any.
func open(profile: PlayerProfile, error: String = "") -> void:
	_profile = profile
	_name.text = profile.pseudo()
	_show_error(error)
	show()
	move_to_front()


func confirm() -> void:
	var error := _profile.rename(_name.text)
	_show_error(error)
	if error == "":
		close()
		name_chosen.emit()


func close() -> void:
	_name.release_focus()
	hide()


func get_name_field() -> LineEdit:
	return _name


func get_error_text() -> String:
	return _error.text


func get_confirm_button() -> Button:
	return _confirm_button


func get_later_button() -> Button:
	return _later_button


func _show_error(error: String) -> void:
	_error.text = "" if error == "" else tr("ui.name.error_%s" % error)
	_error.visible = error != ""
