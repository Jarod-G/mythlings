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
		assert_string_contains(text, tr("shop.%s.teaser" % id) if id != "season" else "Bientôt")
		assert_eq(text.contains("Bientôt"), id == "season", id)
		assert_eq(_market.get_card(id).disabled, id == "season", id)
		var top := _market.get_card(id).get_global_rect().position.y
		assert_gte(top, previous, id)
		previous = top


func test_each_card_shows_its_merchant_the_closed_one_a_lock() -> void:
	await _open()
	assert_true(_market.get_banner().is_loaded())
	for id: String in ["catch_up", "unique_relics", "season"]:
		var card := _market.get_card(id)
		assert_gte(card.size.y, 48.0, id)
		var pictures := card.find_children("*", "TextureRect", true, false)
		assert_true(pictures[0].texture != null, id)
		assert_eq(pictures[0].texture is AtlasTexture, id != "season", id)
	assert_eq(_market.get_card_text("catch_up").get_slice("\n", 0), "Comptoir des Écailles")
	assert_gt(_market.get_chip("scales").get_global_rect().position.y,
			_market.get_banner().get_global_rect().position.y + 140.0, "under the stalls")


func test_no_picture_is_loaded_before_the_screen_shows() -> void:
	var market := MarketScreen.new()
	market.hide()
	add_child_autofree(market)
	market.setup(DataLoader.new())
	assert_false(market.get_banner().is_loaded())
	market.show()
	assert_true(market.get_banner().is_loaded())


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


## #524: a card holds its whole content, nothing on or past its frame.
func test_cards_hold_their_content() -> void:
	await _open()
	for id: String in ["catch_up", "unique_relics", "season"]:
		var card := _market.get_card(id)
		var inner := card.get_global_rect().grow_individual(0, -4, 0, -4)
		for part: Control in card.find_children("*", "Control", true, false):
			assert_true(inner.encloses(part.get_global_rect()), "%s %s" % [id, part.get_class()])
