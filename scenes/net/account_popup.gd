class_name AccountPopup
extends GamePopup
## The account (E14-11, E10-70): link an email and password, sign in, reset a forgotten password,
## sign out, delete. One filled button per step under its fields; the other actions are small links
## below it, then the way out, and "Supprimer mon compte" last in red. Display only: every action
## is the `AccountLink`'s.

enum Mode {STATUS, LINK, CODE, SIGN_IN, FORGOT, RESET, DELETE, REMINDER}

const FIELD := Vector2(0, 48)
## Mode -> [text of the main button, of the way out].
const BUTTONS := {
	Mode.LINK: ["send_code", "cancel"],
	Mode.CODE: ["confirm", "cancel"],
	Mode.SIGN_IN: ["sign_in", "cancel"],
	Mode.FORGOT: ["send_code", "cancel"],
	Mode.RESET: ["confirm", "cancel"],
	Mode.DELETE: ["delete_confirm", "cancel"],
	Mode.REMINDER: ["secure", "later"],
}

var _link: AccountLink
var _mode := Mode.STATUS
var _busy := false

var _info := GamePopup.make_line(&"SmallLabel")
var _email := LineEdit.new()
var _code := LineEdit.new()
var _password := LineEdit.new()
var _error := GamePopup.make_line(&"SmallLabel")
var _links := VBoxContainer.new()
var _check := TextureRect.new()
var _main_button := Button.new()
var _other_button: Button
var _delete_button: Button


func _init() -> void:
	super(Place.TOP)
	for field: LineEdit in [_email, _code, _password]:
		field.custom_minimum_size = FIELD
		field.alignment = HORIZONTAL_ALIGNMENT_CENTER
		field.text_submitted.connect(func(_text: String) -> void: confirm())
	_email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	_code.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_password.secret = true
	_error.add_theme_color_override("font_color", UiPalette.GOLD)
	_check.texture = UiIcons.texture("menu_mark_on", 24)
	_check.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_main_button.theme_type_variation = &"PrimaryButton"
	_main_button.custom_minimum_size = Vector2(0, PRIMARY_HEIGHT)
	_links.add_theme_constant_override("separation", 0)
	# What the step says and asks sits in a card, as in the settings (#775).
	var card := SettingsCard.new()
	var fields := VBoxContainer.new()
	fields.add_theme_constant_override("separation", 8)
	for control: Control in [_check, _info, _email, _code, _password, _error]:
		fields.add_child(control)
	card.add_row(fields)
	for control: Control in [card, _main_button, _links]:
		add_content(control)
	_other_button = add_button("")
	_other_button.theme_type_variation = &"GhostButton"
	_other_button.size_flags_horizontal = SIZE_EXPAND_FILL
	_delete_button = add_button("")
	_style_link(_delete_button, UiPalette.DANGER)
	_delete_button.pressed.connect(func() -> void: _show_mode(Mode.DELETE))
	_main_button.pressed.connect(confirm)
	_other_button.pressed.connect(close)
	hide()


func _ready() -> void:
	_email.placeholder_text = tr("ui.account.email")
	_code.placeholder_text = tr("ui.account.code")
	_password.placeholder_text = tr("ui.account.password") % AccountLink.MIN_PASSWORD


func open(link: AccountLink, mode := Mode.STATUS) -> void:
	_link = link
	_email.text = ""
	if mode == Mode.STATUS and link.pending_email() != "":
		mode = Mode.CODE
	_show_mode(mode)
	show()
	move_to_front()


func close() -> void:
	for field: LineEdit in [_email, _code, _password]:
		field.release_focus()
		field.text = ""
	hide()


## The main button, or Enter in a field.
func confirm() -> void:
	if _busy:
		return
	_busy = true
	_main_button.disabled = true
	_error.hide()
	match _mode:
		Mode.STATUS, Mode.REMINDER:
			_show_mode(Mode.LINK)
		Mode.LINK:
			_step(await _link.request_link(_email.text), Mode.CODE)
		Mode.CODE:
			_step(await _link.confirm_link(_code.text, _password.text), Mode.STATUS)
		Mode.SIGN_IN:
			_step(await _link.sign_in(_email.text, _password.text), Mode.STATUS)
		Mode.FORGOT:
			_step(await _link.request_reset(_email.text), Mode.RESET)
		Mode.RESET:
			_step(await _link.confirm_reset(_email.text, _code.text, _password.text), Mode.STATUS)
		Mode.DELETE:
			_step(await _link.delete_account(), Mode.STATUS)
	_busy = false
	_main_button.disabled = false


## Signs out (the linked status's secondary button).
func sign_out() -> void:
	if _busy:
		return
	_busy = true
	await _link.sign_out()
	_busy = false
	_show_mode(Mode.STATUS)


func get_mode() -> Mode:
	return _mode


func get_info_text() -> String:
	return _info.text


## The filled button of the step, hidden on the linked status (nothing to do there).
func get_main_button() -> Button:
	return _main_button


## "Annuler", "Fermer" or "Plus tard" at the bottom.
func get_other_button() -> Button:
	return _other_button


## "Supprimer mon compte" (linked) or "Supprimer mes données" (anonymous), last on the status.
func get_delete_button() -> Button:
	return _delete_button


func get_error_text() -> String:
	return _error.text if _error.visible else ""


func get_email_field() -> LineEdit:
	return _email


func get_code_field() -> LineEdit:
	return _code


func get_password_field() -> LineEdit:
	return _password


## The small action under the fields named `ui.account.<key>`, null when the mode has none.
func get_link_button(key: String) -> Button:
	return _links.get_node_or_null(key)


func _step(error: String, next: Mode) -> void:
	if error == "":
		_show_mode(next)
		return
	_error.text = tr("ui.account.error_%s" % error)
	_error.show()


func _show_mode(mode: Mode) -> void:
	_mode = mode
	_code.text = ""
	_password.text = ""
	_error.hide()
	var linked := _link.is_linked()
	set_title(tr("ui.account.title"))
	_email.visible = mode in [Mode.LINK, Mode.SIGN_IN, Mode.FORGOT]
	_code.visible = mode in [Mode.CODE, Mode.RESET]
	_password.visible = mode in [Mode.CODE, Mode.SIGN_IN, Mode.RESET]
	match mode:
		Mode.STATUS:
			_info.text = tr("ui.account.linked") % _link.masked_email() if linked \
					else tr("ui.account.unlinked")
		Mode.LINK:
			_info.text = tr("ui.account.link_info")
		Mode.CODE:
			_info.text = tr("ui.account.code_sent") % _link.pending_email()
		Mode.SIGN_IN:
			_info.text = tr("ui.account.sign_in_info")
		Mode.FORGOT:
			_info.text = tr("ui.account.forgot_info")
		Mode.RESET:
			_info.text = tr("ui.account.code_sent") % _email.text.strip_edges()
		Mode.DELETE:
			_info.text = tr("ui.account.delete_info" if linked else "ui.account.delete_data_info")
		Mode.REMINDER:
			_info.text = tr("ui.account.unlinked")
	var keys: Array = BUTTONS.get(mode, ["secure", "close"])
	var done := mode == Mode.STATUS and linked
	_check.visible = done
	_main_button.visible = not done
	_main_button.text = tr("ui.account.%s" % keys[0])
	_main_button.remove_theme_color_override("font_color")
	if mode == Mode.DELETE:
		_main_button.add_theme_color_override("font_color", UiPalette.DANGER)
	_other_button.text = tr("ui.account.%s" % keys[1])
	var erasable := mode == Mode.STATUS and (linked or _link.has_identity())
	_delete_button.visible = erasable
	_delete_button.text = tr("ui.account.delete" if linked else "ui.account.delete_data")
	_build_links(mode, linked)


func _build_links(mode: Mode, linked: bool) -> void:
	for child in _links.get_children():
		_links.remove_child(child)
		child.queue_free()
	match mode:
		Mode.STATUS:
			if linked:
				_add_link("sign_out", sign_out, true)
			else:
				_add_link("have_account", func() -> void: _show_mode(Mode.SIGN_IN))
		Mode.LINK:
			_add_link("have_account", func() -> void: _show_mode(Mode.SIGN_IN))
		Mode.CODE:
			_add_link("other_email", func() -> void:
				_link.cancel_link()
				_show_mode(Mode.LINK))
		Mode.SIGN_IN:
			_add_link("forgot", func() -> void: _show_mode(Mode.FORGOT))


## A secondary action under the main button: a quiet text link, or `outlined` (still secondary).
func _add_link(key: String, action: Callable, outlined := false) -> void:
	var button := Button.new()
	button.name = key
	button.text = tr("ui.account.%s" % key)
	button.custom_minimum_size = FIELD
	button.theme_type_variation = &"GhostButton"
	if not outlined:
		_style_link(button, UiPalette.TEXT_DIM)
	button.pressed.connect(action)
	_links.add_child(button)


## A text link: no frame, small coloured text, still a 48 px touch target.
func _style_link(button: Button, color: Color) -> void:
	button.theme_type_variation = &"GhostButton"
	button.flat = true
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.custom_minimum_size = FIELD
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, color)
