extends GutTest
## E13-7: the catch-up shop screen: packs, price, limit, target, buy by long press.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796126400

var _main: Control
var _screen: CatchUpScreen
var _state: PlayerState
var _shop: Shop


func _open(scales := 500) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["currencies"]["scales"] = scales
	data["monsters"]["ember_fox"] = {"level": 1, "xp": 0, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	_state = PlayerState.from_dict(data)
	_shop = Shop.load_from(DataLoader.new())
	_main = load(MAIN).instantiate()
	_main.player = _state
	_main.clock = func() -> int: return NOW
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.show_tab("catch_up")
	_screen = _main.get_catch_up()
	await wait_process_frames(2)


func test_each_pack_shows_its_goods_price_and_what_is_left() -> void:
	await _open()
	for item in _shop.items():
		var text := _screen.get_card_text(item["id"])
		assert_string_contains(text, str(item["amount"]))
		assert_string_contains(text, "%d écailles" % item["price"])
		assert_string_contains(text, "Reste %d / %d" % [item["weekly_limit"], item["weekly_limit"]])
	assert_true(_screen.get_picker("fragments_pack").visible)
	assert_false(_screen.get_picker("gold_pack").visible)
	assert_eq(_screen.get_picker("essences_pack").item_count, PlayerState.ELEMENTS.size())


func test_a_long_press_buys_for_the_chosen_monster() -> void:
	await _open()
	var price: int = _shop.items()[0]["price"]
	_screen.get_buy_button("fragments_pack").long_pressed.emit()
	assert_eq(_state.get_fragments("ember_fox"), _shop.items()[0]["amount"])
	assert_eq(_state.get_currency("scales"), 500 - price)
	assert_eq(_screen.get_message_text(), "Acheté !")
	assert_string_contains(_screen.get_card_text("fragments_pack"), "Reste 4 / 5")


func test_a_tap_changes_nothing_and_asks_to_hold() -> void:
	await _open()
	var before := _state.to_dict()
	var button := _screen.get_buy_button("gold_pack")
	button.button_down.emit()
	button.button_up.emit()
	button.pressed.emit()
	assert_eq(_state.to_dict(), before)
	assert_eq(_screen.get_message_text(), "Maintenez un bouton pour valider.")


func test_a_pack_that_cannot_be_bought_is_disabled() -> void:
	await _open(0)
	assert_true(_screen.get_buy_button("gold_pack").disabled)
	await _open(500)
	assert_false(_screen.get_buy_button("gold_pack").disabled)
	for i in 5:
		_screen.get_buy_button("gold_pack").long_pressed.emit()
	assert_true(_screen.get_buy_button("gold_pack").disabled)
	assert_string_contains(_screen.get_card_text("gold_pack"), "Épuisé")


func test_the_packs_fit_above_the_bar() -> void:
	await _open()
	var bar: float = _main.get_nav_bar().get_global_rect().position.y
	assert_lte(_screen.get_buy_button("gold_pack").get_global_rect().end.y, bar + 400.0)
	assert_lte(_screen.get_global_rect().end.y, bar)
