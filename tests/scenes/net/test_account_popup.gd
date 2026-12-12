extends GutTest
## E14-11: the account screens in the game, against a fake auth server.

const DIR := "user://test_account_popup"
const URL := "http://server.test"
const NOW := 1796083200

var _main: Control
var _link: AccountLink
var _profile: PlayerProfile
var _state: PlayerState


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
	_state = PlayerState.new_game(NOW)
	var account := PlayerAccount.new(URL, "anon-key", _transport, DIR + "/session.json")
	_link = AccountLink.new(URL, "anon-key", account, _transport, DIR + "/account.json")
	_profile = PlayerProfile.new(PseudoRules.load_from(DataLoader.new()), DIR + "/profile.json",
			account, URL, "anon-key", _transport)


func after_all() -> void:
	for file in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(file))
	DirAccess.remove_absolute(DIR)


func _transport(method: int, url: String, _headers: PackedStringArray, _body: String) -> Dictionary:
	if url.contains("/auth/v1/token") or url.contains("/auth/v1/signup"):
		var id := "user-9" if url.contains("password") else "anon-1"
		return {"status": 200, "body": JSON.stringify({"access_token": "t-" + id,
				"refresh_token": "r", "expires_in": 999999999,
				"user": {"id": id, "email": "jo@mail.com" if id == "user-9" else ""}})}
	if url.contains("/rest/v1/players") and method == HTTPClient.METHOD_GET:
		return {"status": 200, "body": JSON.stringify([{"pseudo": "Ancien", "avatar": 0}])}
	return {"status": 200, "body": "{}"}


func _start() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.player = _state
	_main.link = _link
	_main.profile = _profile
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	add_child_autofree(_main)
	await wait_process_frames(2)
	_main.collect_expeditions()


func test_settings_open_it_and_the_link_asks_for_a_code() -> void:
	await _start()
	var button: Button = _main.get_home().get_account_button()
	assert_true(button.visible)
	button.pressed.emit()
	var popup: AccountPopup = _main.get_account_popup()
	assert_true(popup.visible)
	assert_eq(popup.get_mode(), AccountPopup.Mode.STATUS)
	assert_string_contains(popup.get_info_text(), "sauvegardée")
	popup.get_main_button().pressed.emit()
	assert_eq(popup.get_mode(), AccountPopup.Mode.LINK)
	popup.get_email_field().text = "nope"
	await popup.confirm()
	assert_ne(popup.get_error_text(), "")
	popup.get_email_field().text = "jo@mail.com"
	await popup.confirm()
	assert_eq(popup.get_mode(), AccountPopup.Mode.CODE)
	assert_string_contains(popup.get_info_text(), "jo@mail.com")
	_main.go_back()
	assert_false(popup.visible)


func test_signing_in_takes_the_name_of_the_account() -> void:
	await _start()
	_main.show_account()
	var popup: AccountPopup = _main.get_account_popup()
	popup.get_link_button("have_account").pressed.emit()
	popup.get_email_field().text = "jo@mail.com"
	popup.get_password_field().text = "longpassword"
	await popup.confirm()
	await wait_process_frames(2)
	assert_eq(popup.get_mode(), AccountPopup.Mode.STATUS)
	assert_string_contains(popup.get_info_text(), "j***@mail.com")
	assert_eq(_profile.pseudo(), "Ancien")
	_main.show_profile()
	var screen: ProfileScreen = _main.get_profile_screen()
	assert_string_contains(screen.get_account_text(), "j***@mail.com")


func test_the_reminder_comes_once_on_home() -> void:
	var data := _state.to_dict()
	data["storyteller"]["rank"] = AccountLink.REMINDER_RANK
	_state = PlayerState.from_dict(data)
	await _start()
	_main.show_home()
	var popup: AccountPopup = _main.get_account_popup()
	assert_true(popup.visible)
	assert_eq(popup.get_mode(), AccountPopup.Mode.REMINDER)
	popup.get_other_button().pressed.emit()
	_main.show_home()
	assert_false(popup.visible)


## The controls of the popup that show, top to bottom, as the player sees them.
func _order(popup: AccountPopup) -> Array[Control]:
	var shown: Array[Control] = []
	for node in popup.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and (control is Button or control is LineEdit):
			shown.append(control)
	shown.sort_custom(func(a: Control, b: Control) -> bool:
		return a.get_global_rect().position.y < b.get_global_rect().position.y)
	return shown


func test_the_first_step_has_one_big_button_and_a_small_link() -> void:
	await _start()
	_main.show_account()
	var popup: AccountPopup = _main.get_account_popup()
	await wait_process_frames(2)
	var main := popup.get_main_button()
	assert_eq(main.text, tr("ui.account.secure"))
	assert_gte(main.size.y, 56.0)
	var link := popup.get_link_button("have_account")
	assert_lt(main.get_global_rect().position.y, link.get_global_rect().position.y)
	var erase := popup.get_delete_button()
	assert_true(erase.visible, "an anonymous id may hold online data")
	assert_eq(erase.text, tr("ui.account.delete_data"))
	assert_eq(_order(popup), [main, link, popup.get_other_button(), erase])
	erase.pressed.emit()
	assert_eq(popup.get_mode(), AccountPopup.Mode.DELETE)
	assert_eq(popup.get_info_text(), tr("ui.account.delete_data_info"))
	popup.get_other_button().pressed.emit()
	assert_false(popup.visible)
	assert_gte(link.size.y, 48.0)


func test_a_field_step_puts_its_button_first_and_the_links_after() -> void:
	await _start()
	_main.show_account()
	var popup: AccountPopup = _main.get_account_popup()
	popup.get_link_button("have_account").pressed.emit()
	await wait_process_frames(2)
	assert_eq(popup.get_mode(), AccountPopup.Mode.SIGN_IN)
	assert_eq(_order(popup), [popup.get_email_field(), popup.get_password_field(),
			popup.get_main_button(), popup.get_link_button("forgot"), popup.get_other_button()])
	assert_eq(popup.get_other_button().text, tr("ui.account.cancel"))
	popup.get_other_button().pressed.emit()
	assert_false(popup.visible)


func test_the_code_step_keeps_change_address_below_and_cancel_available() -> void:
	await _start()
	_main.show_account()
	var popup: AccountPopup = _main.get_account_popup()
	popup.get_main_button().pressed.emit()
	popup.get_email_field().text = "jo@mail.com"
	await popup.confirm()
	await wait_process_frames(2)
	assert_eq(popup.get_mode(), AccountPopup.Mode.CODE)
	assert_eq(_order(popup), [popup.get_code_field(), popup.get_password_field(),
			popup.get_main_button(), popup.get_link_button("other_email"), popup.get_other_button()])
	assert_eq(popup.get_other_button().text, tr("ui.account.cancel"))


func test_linked_shows_the_status_first_and_delete_last() -> void:
	await _start()
	_main.show_account()
	var popup: AccountPopup = _main.get_account_popup()
	popup.get_link_button("have_account").pressed.emit()
	popup.get_email_field().text = "jo@mail.com"
	popup.get_password_field().text = "longpassword"
	await popup.confirm()
	await wait_process_frames(2)
	assert_eq(popup.get_mode(), AccountPopup.Mode.STATUS)
	assert_false(popup.get_main_button().visible, "no filled button on a linked account")
	assert_string_contains(popup.get_info_text(), "j***@mail.com")
	var sign_out := popup.get_link_button("sign_out")
	var delete := popup.get_delete_button()
	assert_eq(_order(popup), [sign_out, popup.get_other_button(), delete])
	assert_eq(delete.text, tr("ui.account.delete"))
	assert_eq(delete.get_theme_color("font_color"), UiPalette.DANGER)
	delete.pressed.emit()
	assert_eq(popup.get_mode(), AccountPopup.Mode.DELETE, "the confirmation step stays")
	assert_eq(popup.get_main_button().text, tr("ui.account.delete_confirm"))
	assert_eq(popup.get_other_button().text, tr("ui.account.cancel"))
	popup.get_other_button().pressed.emit()
	sign_out.pressed.emit()
	await wait_process_frames(2)
	assert_false(_link.is_linked())


func test_no_account_button_without_a_server() -> void:
	_link = null
	await _start()
	assert_false(_main.get_home().get_account_button().visible)


func test_nothing_to_delete_without_an_online_identity() -> void:
	var down := func(_m: int, _u: String, _h: PackedStringArray, _b: String) -> Dictionary:
		return {"status": 0, "body": ""}
	var account := PlayerAccount.new(URL, "anon-key", down, DIR + "/none_session.json")
	var link := AccountLink.new(URL, "anon-key", account, down, DIR + "/none_account.json")
	assert_false(link.has_identity())
	var popup := AccountPopup.new()
	add_child_autofree(popup)
	popup.open(link)
	assert_false(popup.get_delete_button().visible)
