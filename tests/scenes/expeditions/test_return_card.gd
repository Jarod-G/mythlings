extends GutTest
## #875: the card of the return on Home.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200
const HOUR := 3600

var _main: Control
var _now := NOW


func before_each() -> void:
	_now = NOW


## The game left at NOW, opened `away` seconds later.
func _open(away: int) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	for id in ["ember_fox", "tide_sprite"]:
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": NOW}
	_now = NOW + away
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return _now
	_main.last_seen.at = NOW
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(3)


func test_under_two_hours_no_card_and_no_panel() -> void:
	await _open(2 * HOUR - 60)
	assert_false(_main.get_return_card().visible)
	assert_false(_main.get_expedition_popup().visible)


func test_after_two_hours_one_card_that_takes_all() -> void:
	await _open(3 * HOUR)
	var card: ReturnCardPopup = _main.get_return_card()
	assert_true(card.visible)
	assert_false(_main.get_expedition_popup().visible)
	assert_eq(card.get_lines().size(), 1)
	card.get_take_button().pressed.emit()
	assert_false(card.visible)
	assert_gt(_main.player.get_currency("gold"), 0)


func test_back_closes_and_takes_nothing() -> void:
	await _open(3 * HOUR)
	_main.go_back()
	assert_false(_main.get_return_card().visible)
	assert_eq(_main.player.get_currency("gold"), 0)


func test_a_tap_outside_closes_and_takes_nothing() -> void:
	await _open(3 * HOUR)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = false
	_main.get_return_card().gui_input.emit(click)
	assert_false(_main.get_return_card().visible)
	assert_eq(_main.player.get_currency("gold"), 0)


func test_pausing_remembers_when_the_player_left() -> void:
	await _open(60)
	_now = NOW + 500
	_main.notification(NOTIFICATION_APPLICATION_PAUSED)
	assert_eq(_main.last_seen.at, NOW + 500)


func test_the_visitor_of_the_day_has_its_line() -> void:
	await _open(3 * HOUR)
	var card: ReturnCardPopup = _main.get_return_card()
	card.show_contents(3 * HOUR, {"expeditions": {}, "plants": {}, "chest": {}, "visitor": true})
	assert_eq(card.get_lines(), PackedStringArray(["Visiteur : au camp"]))
