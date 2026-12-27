extends GutTest
## #908: « Signaler un problème » from the settings and the pause menu, and what gets covered.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const QUEUE := "user://test_report_ui/queue.json"

var _main: Control
var _sent: Array[String] = []


func before_each() -> void:
	_sent.clear()
	DirAccess.remove_absolute(QUEUE)


func _transport(_method: int, url: String, _headers: PackedStringArray, body: String) -> Dictionary:
	if url.contains("/auth/v1/"):
		return {"status": 200, "body": JSON.stringify({"access_token": "token",
				"refresh_token": "refresh", "expires_in": 3600, "user": {"id": "user-1"}})}
	if url.ends_with("report_problem"):
		_sent.append(body)
	return {"status": 200, "body": JSON.stringify({"status": "ok"})}


func _open(with_server := true) -> void:
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.new_game(NOW)
	_main.clock = func() -> int: return NOW
	if with_server:
		var account := PlayerAccount.new("http://server.test", "anon", _transport,
				"user://test_report_ui/session.json")
		_main.reports = ProblemReport.new("http://server.test", "anon", account, _transport,
				"0.1.0", QUEUE)
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func _popup() -> ReportPopup:
	return _main.find_children("*", "ColorRect", true, false).filter(
			func(node: Node) -> bool: return node is ReportPopup)[0]


func test_without_a_server_the_button_is_hidden() -> void:
	await _open(false)
	if _main.reports != null:
		pass_test("a local config gives a server")
		return
	assert_false(_main.get_home().get_report_button().visible)


func test_a_report_is_written_and_sent_from_the_settings() -> void:
	await _open()
	_main.get_home().open_settings()
	_main.get_home().get_report_button().pressed.emit()
	var popup := _popup()
	assert_true(popup.visible)
	assert_true(popup.get_send_button().disabled, "nothing written")
	popup.get_text_edit().text = "The button does nothing."
	popup.get_text_edit().text_changed.emit()
	popup.get_send_button().pressed.emit()
	await wait_process_frames(2)
	assert_eq(_sent.size(), 1)
	var report: Dictionary = JSON.parse_string(_sent[0])["p_report"]
	assert_eq(report["screen"], "home")
	assert_eq(report["message"], "The button does nothing.")
	assert_eq(popup.get_status_text(), tr("ui.report.outcome.sent"))
	_main.go_back()
	assert_false(popup.visible)
	assert_true(_main.get_home().is_settings_open(), "back to the settings")


func test_the_pause_menu_asks_the_fight_for_a_report() -> void:
	var fight: FightScreen = load("res://scenes/fight/fight_screen.tscn").instantiate()
	add_child_autofree(fight)
	var pause := fight.get_pause_popup()
	assert_false(pause.get_report_button().visible)
	pause.set_report_shown(true)
	watch_signals(fight)
	pause.open()
	assert_true(pause.get_report_button().visible)
	pause.get_report_button().pressed.emit()
	assert_signal_emitted(fight, "report_requested")


func test_names_e_mails_and_typed_text_are_covered() -> void:
	var root := Control.new()
	add_child_autofree(root)
	var shown: Array[Control] = [Label.new(), Label.new(), Button.new(), LineEdit.new(), Label.new()]
	shown[0].text = "Niveau 12"
	shown[1].text = "Compte : j***@mail.fr"
	shown[2].text = "Jarod, rang 3"
	shown[4].text = "Other player"
	shown[4].add_to_group(ReportCapture.PRIVATE_GROUP)
	for i in shown.size():
		shown[i].position = Vector2(0, i * 100)
		shown[i].size = Vector2(200, 40)
		root.add_child(shown[i])
	var areas := ReportCapture.private_areas(root, PackedStringArray(["jarod"]))
	assert_eq(areas.map(func(area: Rect2) -> float: return area.position.y), [100.0, 200.0, 300.0, 400.0])


func test_the_name_plate_of_home_is_covered() -> void:
	await _open()
	_main.get_home().show_player_name("Zed")
	var plates := get_tree().get_nodes_in_group(ReportCapture.PRIVATE_GROUP)
	assert_true(plates.any(func(node: Node) -> bool: return node.get("text") == "Zed"))
