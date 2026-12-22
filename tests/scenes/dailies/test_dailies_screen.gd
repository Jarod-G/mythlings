extends GutTest
## E5-6: today's quests, opened from the Home side menu. The login calendar is gone (E5-12).

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const DAY := 86400

var _main: Control
var _screen: DailiesScreen
var _state: PlayerState
var _now := NOW


## Opens Home for a player of `rank` whose save still holds `days` days of the old calendar.
func _open(rank := 3, days := 0) -> void:
	_now = NOW
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	data["calendar"] = {"days": days, "last_login_day": "2026-01-01" if days > 0 else ""}
	for id in ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]:
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	_state = PlayerState.from_dict(data)
	assert_not_null(_state)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return _now
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)


func _tap_card() -> void:
	_main.get_home().get_quests_button().pressed.emit()
	_screen = _main.get_dailies_screen()
	await wait_process_frames(2)


func _back() -> void:
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)


func test_five_quests_with_progress_and_rewards() -> void:
	await _open()
	await _tap_card()
	assert_true(_screen.visible)
	var ids := _screen.get_quest_ids()
	assert_eq(ids.size(), 5)
	var text := _screen.get_quest_text(ids[0])
	for part in ["0 / ", "10", "1", "40"]:
		assert_string_contains(text, part)
	assert_true(_screen.get_claim_button(ids[0]).disabled)


func test_a_finished_quest_is_claimed_once() -> void:
	await _open()
	await _tap_card()
	var id: String = _screen.get_quest_ids()[0]
	_state.add_quest_progress(id, 100, Dailies.load_from(DataLoader.new()).quest(id)["goal"], NOW)
	_screen.show_state(_state)
	var scales := _state.get_currency("scales")
	var button := _screen.get_claim_button(id)
	assert_false(button.disabled)
	button.pressed.emit()
	assert_eq(_state.get_currency("scales"), scales + 10)
	button = _screen.get_claim_button(id)
	assert_true(button.disabled)
	assert_eq(button.text, "Récupéré")
	var toasts := get_tree().get_nodes_in_group(Toast.GROUP)
	assert_eq(toasts.size(), 1)
	assert_eq(toasts[0].kind, "reward")
	assert_eq(toasts[0].get_text(), "Récompense récupérée")


## E11-5: a screen outside the tabs fades in like them, and not with reduce motion.
func test_the_screen_fades_in_unless_motion_is_reduced() -> void:
	var was := Motion.is_reduced()
	var path := Motion.path
	Motion.path = "user://test_dailies_motion.cfg"
	await _open()
	for reduced: bool in [false, true]:
		Motion.set_reduced(reduced)
		_main.get_home().get_quests_button().pressed.emit()
		_screen = _main.get_dailies_screen()
		assert_eq(_screen.modulate.a, 1.0 if reduced else 0.0, "reduced %s" % reduced)
		await wait_seconds(0.3)
		assert_eq(_screen.modulate.a, 1.0)
		_back()
	DirAccess.remove_absolute(Motion.path)
	Motion.path = path
	Motion.set_reduced(was)


## Finishes the first `count` quests of the screen.
func _finish(count: int) -> Array:
	var rules := Dailies.load_from(DataLoader.new())
	var ids := _screen.get_quest_ids().slice(0, count)
	for id: String in ids:
		_state.add_quest_progress(id, 100, rules.quest(id)["goal"], NOW)
	_screen.show_state(_state)
	return ids


func test_claim_all_shows_from_two_finished_quests() -> void:
	await _open()
	await _tap_card()
	assert_false(_screen.get_claim_all_button().visible)
	_finish(1)
	assert_false(_screen.get_claim_all_button().visible)
	_finish(2)
	assert_true(_screen.get_claim_all_button().visible)
	assert_eq(_screen.get_claim_all_button().text, "Tout récupérer (2)")


func test_claim_all_pays_once_and_sums_up() -> void:
	await _open()
	await _tap_card()
	var ids := _finish(3)
	assert_eq(_screen.get_summary_text(), "")
	_screen.get_claim_all_button().pressed.emit()
	assert_eq(_state.get_currency("scales"), 30)
	assert_false(_screen.get_claim_all_button().visible)
	for id: String in ids:
		assert_true(_screen.get_claim_button(id).disabled)
	for part in ["Récupéré : 30 · 3 · 3 · 120"]:
		assert_string_contains(_screen.get_summary_text(), part)
	_back()
	await _tap_card()
	assert_eq(_screen.get_summary_text(), "", "gone on the next visit")


func test_the_old_calendar_data_is_kept_and_grants_nothing() -> void:
	await _open(3, 6)
	assert_eq(_state.get_calendar(), {"days": 6, "last_login_day": "2026-01-01"})
	assert_eq(_state.get_currency("scales"), 0)
	assert_eq(_state.get_currency("awakening_shards"), 0)
	_now = NOW + DAY
	_main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_eq(_state.get_calendar()["days"], 6)
	assert_eq(_state.get_currency("scales"), 0)


func test_a_new_day_draws_new_quests() -> void:
	await _open()
	await _tap_card()
	var day: String = _state.get_dailies()["day"]
	_now = NOW + DAY
	_main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_gt(_state.get_dailies()["day"], day)


func test_no_popup() -> void:
	await _open()
	assert_false(_main.get_dailies_screen().visible)
	assert_true(_main.is_home_shown())


func test_locked_before_rank_3() -> void:
	await _open(2)
	assert_eq(_state.get_dailies()["quests"].size(), 0)
	assert_string_contains(_main.get_home().get_quests_status(), "Rang de Conteur 3")
	await _tap_card()
	assert_false(_screen.visible)


func test_back_and_the_home_tab_leave_the_screen() -> void:
	await _open()
	await _tap_card()
	_back()
	assert_false(_screen.visible)
	assert_true(_main.is_home_shown())
	await _tap_card()
	_main.get_nav_bar().get_tab_button("home").pressed.emit()
	assert_false(_screen.visible)


## #773 review: the amber frame says a quest is ready; no "!" covers the button.
func test_no_bang_on_the_claim_buttons() -> void:
	await _open()
	await _tap_card()
	_finish(2)
	for button: Button in [_screen.get_claim_button(_screen.get_quest_ids()[0]),
			_screen.get_claim_all_button()]:
		assert_eq(button.find_children("*", "Badge", true, false), [], button.text)


## #773: ready first, claimed last, the time before the next ones, a line when all is done.
func test_cards_are_ordered_and_all_claimed_says_so() -> void:
	await _open()
	await _tap_card()
	assert_string_starts_with(_screen.get_next_text(), "Dans ")
	var last: String = _screen.get_quest_ids()[4]
	_state.add_quest_progress(last, 100, Dailies.load_from(DataLoader.new()).quest(last)["goal"], NOW)
	_screen.show_state(_state)
	assert_eq(_screen.get_quest_ids()[0], last, "the ready one comes first")
	_screen.get_claim_button(last).pressed.emit()
	assert_eq(_screen.get_quest_ids()[4], last, "then goes last")
	assert_eq(_screen.get_done_text(), "")
	_finish(4)
	_screen.get_claim_all_button().pressed.emit()
	assert_ne(_screen.get_done_text(), "")


func test_the_board_fits_with_big_touch_targets() -> void:
	await _open()
	await _tap_card()
	_finish(2)
	await wait_process_frames(2)
	var area := Rect2(_main.global_position, Vector2(360, 640))
	var bar: float = _main.get_nav_bar().get_global_rect().position.y
	for button: Button in [_screen.get_claim_all_button(), _screen.get_help_button(),
			_screen.get_claim_button(_screen.get_quest_ids()[0])]:
		assert_true(area.encloses(button.get_global_rect()), button.text)
		assert_gte(button.size.y, 44.0, button.text)
	assert_lte(_screen.get_claim_all_button().get_global_rect().end.y, bar)


## #779: the chest of the day fills with each claim and opens by hand, once.
func test_the_chest_opens_once_every_quest_is_claimed() -> void:
	await _open()
	await _tap_card()
	var rules := Dailies.load_from(DataLoader.new())
	for id: String in _screen.get_quest_ids():
		_state.add_quest_progress(id, 100, rules.quest(id)["goal"], NOW)
	_screen.show_state(_state)
	var row := _screen.get_chest_row()
	assert_false(row.get_open_button().visible, "nothing claimed yet")
	row.get_chest_button().pressed.emit()
	assert_true(InfoTooltip.is_open(), "says what it holds")
	InfoTooltip.close_open()
	_screen.get_claim_all_button().pressed.emit()
	assert_true(row.get_open_button().visible, "claiming all leaves the chest closed")
	assert_string_contains(row.get_text(), "5 / 5")
	var shards := _state.get_currency("awakening_shards")
	row.get_open_button().pressed.emit()
	assert_eq(_state.get_currency("awakening_shards"), shards + 2)
	assert_false(row.get_open_button().visible)
	assert_string_contains(row.get_text(), tr("ui.dailies.chest_opened"))
	var area := Rect2(_main.global_position, Vector2(360, 640))
	assert_true(area.encloses(row.get_global_rect()))


func test_a_chest_left_closed_is_told_the_next_day() -> void:
	await _open()
	await _tap_card()
	var rules := Dailies.load_from(DataLoader.new())
	for id: String in _screen.get_quest_ids():
		_state.add_quest_progress(id, 100, rules.quest(id)["goal"], NOW)
	rules.claim_all(_state, NOW)
	var scales := _state.get_currency("scales")
	_back()
	_now = NOW + DAY
	await _tap_card()
	assert_eq(_state.get_currency("scales"), scales + 20)
	var popup: GamePopup = _main.get_chest_popup()
	assert_not_null(popup)
	popup.get_button(0).pressed.emit()
	await wait_process_frames(2)
	assert_null(_main.get_chest_popup())


## A day with every quest claimed and the chest left closed.
func _leave_the_chest_closed() -> void:
	var rules := Dailies.load_from(DataLoader.new())
	for entry: Dictionary in _state.get_dailies()["quests"]:
		_state.add_quest_progress(entry["id"], 100, rules.quest(entry["id"])["goal"], NOW)
	rules.claim_all(_state, NOW)


func test_the_chest_of_yesterday_waits_for_the_expedition_gains() -> void:
	await _open()
	_main.collect_expeditions()
	_leave_the_chest_closed()
	_now = NOW + DAY
	_main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_true(_main.get_expedition_popup().visible)
	assert_null(_main.get_chest_popup(), "one popup at a time")
	_main.collect_expeditions()
	assert_not_null(_main.get_chest_popup())
	_back()
	assert_null(_main.get_chest_popup(), "back reads it")


func test_the_chest_of_yesterday_waits_for_the_fight_to_end() -> void:
	await _open()
	_leave_the_chest_closed()
	var team: Array[Dictionary] = []
	for unit: Dictionary in PrototypeEncounter.roster().slice(0, 5):
		unit.merge({"row": team.size() % 2, "col": team.size() % 3})
		team.append(unit)
	_main.start_fight(team)
	_now = NOW + DAY
	_main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_null(_main.get_chest_popup(), "nothing over a fight")
	_main.show_home()
	if _main.get_expedition_popup().visible:
		_main.collect_expeditions()
	assert_not_null(_main.get_chest_popup())
