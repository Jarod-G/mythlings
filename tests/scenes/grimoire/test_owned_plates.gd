extends GutTest
## The Souls and gold totals on the sheet and the grid (#902).

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _state: PlayerState
var _grimoire: GrimoireScreen


func _start(souls: int, level := 1) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["monsters"]["ember_fox"] = {"level": level, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	data["currencies"]["souls"] = souls
	data["currencies"]["gold"] = 900000
	_state = PlayerState.from_dict(data)
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	_main.quit_app = func() -> void: pass
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.show_tab("grimoire")
	_grimoire = _main._grimoire
	await wait_process_frames(2)


func _open_fox() -> void:
	_grimoire.open_sheet("ember_fox")
	_grimoire.open_upgrade("ember_fox")
	await wait_process_frames(3)


func _plate(currency: String) -> OwnedPlate:
	return _grimoire.get_sheet().get_plate(currency)


func test_the_totals_follow_every_level() -> void:
	await _start(48200)
	assert_eq(_grimoire.get_souls_plate().get_amount_text(), NumberFormat.compact(48200))
	await _open_fox()
	assert_eq(_plate("souls").get_amount_text(), NumberFormat.compact(48200))
	assert_eq(_plate("gold").get_amount_text(), NumberFormat.compact(900000))
	_grimoire.get_upgrade_screen().level_up()
	var left := _state.get_currency("souls")
	assert_lt(left, 48200)
	assert_eq(_plate("souls").get_amount_text(), NumberFormat.compact(left))
	_grimoire.close_sheet()
	assert_eq(_grimoire.get_souls_plate().get_amount_text(), NumberFormat.compact(left))


func test_the_grid_title_stays_clear_of_the_plate() -> void:
	await _start(48200)
	var title: Label = _grimoire.find_child("Title", true, false)
	assert_false(_grimoire.get_souls_plate().get_global_rect().intersects(title.get_global_rect()))


func test_a_short_currency_has_a_red_edge() -> void:
	await _start(0)
	await _open_fox()
	assert_true(_plate("souls").is_short())
	assert_false(_plate("gold").is_short())


func test_at_the_cap_the_totals_stay_without_an_edge() -> void:
	await _start(0, 30)
	await _open_fox()
	assert_true(_plate("souls").visible)
	assert_false(_plate("souls").is_short())


func test_the_plates_stay_clear_of_the_monster_arrows_and_title() -> void:
	await _start(48200)
	await _open_fox()
	var sheet := _grimoire.get_sheet()
	var portrait := sheet.get_stage().get_portrait().get_global_rect()
	for currency: String in ["souls", "gold"]:
		var rect := _plate(currency).get_global_rect()
		for other: Control in [sheet.get_previous_button(), sheet.get_next_button(),
				sheet.get_info_button()]:
			assert_false(rect.intersects(other.get_global_rect()), currency)
		assert_false(rect.intersects(portrait), currency)


func test_a_tap_gives_the_exact_total_and_where_to_earn_it() -> void:
	await _start(48200)
	_grimoire.get_souls_plate().get_button().pressed.emit()
	assert_true(InfoTooltip.is_open())
	var tooltip: InfoTooltip = InfoTooltip._open
	assert_string_contains(tooltip.get_body_text(), "48200")
	(tooltip.get_actions()[0] as Button).pressed.emit()
	assert_true(_main.get_campaign().visible)
