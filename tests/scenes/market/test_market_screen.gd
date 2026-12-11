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


func test_one_card_per_shop_in_order_the_unbuilt_ones_soon_with_their_teaser() -> void:
	await _open()
	var previous := -1.0
	for id: String in ["catch_up", "unique_relics", "season"]:
		var text := _market.get_card_text(id)
		assert_string_contains(text, tr("shop.%s.name" % id))
		assert_string_contains(text, tr("shop.%s.teaser" % id) if id == "catch_up" else "Bientôt")
		assert_eq(text.contains("Bientôt"), id != "catch_up", id)
		assert_eq(_market.get_card(id).disabled, id != "catch_up", id)
		var top := _market.get_card(id).get_global_rect().position.y
		assert_gte(top, previous, id)
		previous = top


func test_the_open_shop_is_a_big_card_and_the_others_small_locked_tiles_below_it() -> void:
	await _open()
	var big := _market.get_card("catch_up").get_global_rect()
	assert_gte(big.size.y, 100.0)
	for id: String in ["unique_relics", "season"]:
		var tile := _market.get_card(id).get_global_rect()
		assert_lt(tile.size.y, big.size.y, id)
		assert_gte(tile.position.y, big.end.y, id)
		assert_gte(tile.size.y, 48.0)
	assert_eq(_market.get_card_text("catch_up").get_slice("\n", 0), "Comptoir des Écailles")


func test_the_cards_fit_above_the_bar() -> void:
	await _open()
	var bar: float = _main.get_nav_bar().get_global_rect().position.y
	for id: String in ["catch_up", "unique_relics", "season"]:
		assert_lte(_market.get_card(id).get_global_rect().end.y, bar, id)


func test_the_catch_up_card_opens_its_shop_and_back_returns() -> void:
	await _open()
	_market.get_card("catch_up").pressed.emit()
	assert_true(_main.get_catch_up().visible)
	assert_false(_market.visible)
	assert_eq(_main.get_nav_bar().get_current(), "shop")
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_true(_market.visible)
	assert_false(_main.get_catch_up().visible)
	_market.get_card("catch_up").pressed.emit()
	_main.get_catch_up().get_back_button().pressed.emit()
	assert_true(_market.visible)


## #524: no text of the Marché under the 13 px minimum, the locked tiles' titles included.
func test_no_text_under_the_smallest_size() -> void:
	await _open()
	for label: Label in _market.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			assert_gte(label.get_theme_font_size(&"font_size"), 13, label.text)


## #524: a locked tile holds its whole content, nothing on or past its frame.
func test_locked_tiles_hold_their_content() -> void:
	await _open()
	for id: String in ["unique_relics", "season"]:
		var tile := _market.get_card(id)
		var inner := tile.get_global_rect().grow_individual(0, -4, 0, -4)
		for part: Control in tile.find_children("*", "Control", true, false):
			assert_true(inner.encloses(part.get_global_rect()), "%s %s" % [id, part.get_class()])
