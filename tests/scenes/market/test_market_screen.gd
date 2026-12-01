extends GutTest
## E11-11: the Marché tab: the shop currencies and one card per shop.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796083200

var _main: Control
var _market: MarketScreen


func _open(scales := 120, shards := 3) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["currencies"]["scales"] = scales
	data["currencies"]["mist_shards"] = shards
	_main = load(MAIN).instantiate()
	_main.player = PlayerState.from_dict(data)
	_main.clock = func() -> int: return NOW
	var frame := Control.new()
	frame.size = Vector2(360, 640)
	add_child_autofree(frame)
	frame.add_child(_main)
	await wait_process_frames(2)
	_main.get_nav_bar().get_tab_button("shop").pressed.emit()
	_market = _main.get_market()
	await wait_process_frames(2)


func test_the_currencies_come_first_with_their_balance() -> void:
	await _open()
	assert_true(_market.get_chip("scales").get_icon() != null)
	assert_ne(_market.get_chip("scales").get_icon(), _market.get_chip("mist_shards").get_icon())
	var scales: Rect2 = _market.get_chip("scales").get_global_rect()
	assert_lt(scales.end.y, _market.get_card("catch_up").get_global_rect().position.y)


func test_one_card_per_shop_in_order_each_soon_with_its_teaser() -> void:
	await _open()
	var previous := -1.0
	for id: String in ["catch_up", "unique_relics", "season"]:
		var text := _market.get_card_text(id)
		assert_string_contains(text, tr("shop.%s.name" % id))
		assert_string_contains(text, "Bientôt")
		assert_string_contains(text, tr("shop.%s.teaser" % id))
		assert_true(_market.get_card(id).disabled, id)
		var top := _market.get_card(id).get_global_rect().position.y
		assert_gt(top, previous, id)
		previous = top


func test_the_cards_fit_above_the_bar() -> void:
	await _open()
	var bar: float = _main.get_nav_bar().get_global_rect().position.y
	for id: String in ["catch_up", "unique_relics", "season"]:
		assert_lte(_market.get_card(id).get_global_rect().end.y, bar, id)
