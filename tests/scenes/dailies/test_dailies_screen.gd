extends GutTest
## E5-6: today's quests and the 28-day calendar, opened from the Home card.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const DAY := 86400

var _main: Control
var _screen: DailiesScreen
var _state: PlayerState
var _now := NOW


## Opens Home for a player of `rank` who logged in `days` days before today.
func _open(rank := 3, days := 0) -> void:
	_now = NOW
	var data := PlayerState.new_game(NOW).to_dict()
	data["storyteller"]["rank"] = rank
	data["calendar"] = {"days": days, "last_login_day": "2026-01-01" if days > 0 else ""}
	for id in ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]:
		data["monsters"][id] = {"level": 1, "xp": 0, "stars": 0, "relics": [null, null],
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
	for part in ["0 / ", "10 écailles", "1 éclat", "40 XP"]:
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
	assert_eq(button.text, "Reçu")


func test_opening_the_game_credits_one_calendar_day() -> void:
	await _open()
	assert_eq(_state.get_calendar()["days"], 1)
	await _tap_card()
	assert_eq(_state.get_calendar()["days"], 1, "once a day")
	assert_eq(_screen.get_calendar_size(), 28)
	assert_eq(_screen.get_days_done(), 1)


func test_a_missed_day_loses_nothing() -> void:
	await _open(3, 6)
	await _tap_card()
	assert_eq(_screen.get_days_done(), 7)
	_now = NOW + 10 * DAY
	_main.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	assert_eq(_screen.get_days_done(), 8)


func test_the_calendar_starts_over_after_day_28() -> void:
	await _open(3, 28)
	await _tap_card()
	assert_eq(_screen.get_days_done(), 1)


func test_no_popup() -> void:
	await _open()
	assert_false(_main.get_dailies_screen().visible)
	assert_true(_main.is_home_shown())


func test_locked_before_rank_3() -> void:
	await _open(2)
	assert_eq(_state.get_calendar()["days"], 0)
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


func test_the_calendar_button_opens_the_screen() -> void:
	await _open()
	_main.get_home().get_calendar_button().pressed.emit()
	await wait_process_frames(3)
	var screen: DailiesScreen = _main.get_dailies_screen()
	assert_true(screen.visible)
	assert_false(_main.is_home_shown())
