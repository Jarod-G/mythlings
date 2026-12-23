extends GutTest
## E13-7: the catch-up shop screen: packs, price, limit, target, tiles, target sheet, confirmation, reward pop.

const MAIN := "res://scenes/main.tscn"
const NOW := 1796126400

var _main: Control
var _screen: CatchUpScreen
var _state: PlayerState
var _shop: Shop


func _open(scales := 500) -> void:
	var data := PlayerState.new_game(NOW).to_dict()
	data["currencies"]["scales"] = scales
	data["monsters"]["ember_fox"] = {"level": 1, "stars": 0, "relics": [null, null],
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


func test_each_tile_shows_quantity_goods_stock_and_price() -> void:
	await _open()
	for item in _shop.items():
		var text := _screen.get_tile_text(item["id"])
		assert_string_contains(text, "+" + NumberFormat.compact(item["amount"]))
		assert_string_contains(text, tr("shop.kind.%s" % item["kind"]))
		assert_string_contains(text, "%d sur %d" % [item["weekly_limit"], item["weekly_limit"]])
		assert_string_contains(text, str(item["price"]))
		assert_false(_screen.is_sold_out(item["id"]))
	assert_eq(_screen.get_tile("gold_pack").get_parent().columns, 2, "two by two")
	assert_eq(_screen.get_restock_text(), "Nouveau stock dans %d j" % ceili(Shop.restock_in(NOW) / 86400.0))


func test_a_pack_for_a_monster_is_bought_in_one_step() -> void:
	await _open()
	var item: Dictionary = _shop.items()[0]
	_screen.tap("fragments_pack")
	var sheet := _screen.get_popup()
	assert_eq(sheet.get_title_text(), tr("shop.kind.fragments"))
	assert_eq(sheet.get_target_choices(), ["ember_fox"] as Array[String])
	assert_string_contains(sheet.get_change_text(), "0 » 10 sur 10, éveil prêt !")
	assert_string_contains(sheet.get_left_text(), str(500 - item["price"]))
	sheet.get_step_button(1).pressed.emit()
	assert_eq(sheet.get_packs(), 2)
	assert_string_contains(sheet.get_change_text(), "0 » 20 sur 10")
	assert_string_contains(sheet.get_price_text(), str(2 * item["price"]))
	assert_eq(_state.get_currency("scales"), 500, "nothing is paid before the button")
	sheet.get_buy_button().pressed.emit()
	assert_eq(_state.get_fragments("ember_fox"), 2 * item["amount"])
	assert_eq(_state.get_currency("scales"), 500 - 2 * item["price"])
	assert_false(sheet.visible, "no popup left to close")
	assert_eq(_screen.get_stall().get_line(), tr("ui.shop.thanks"))
	assert_string_contains(_screen.get_tile_text("fragments_pack"), "3 sur 5")


func test_an_element_pack_offers_the_elements() -> void:
	await _open()
	_screen.tap("essences_pack")
	assert_eq(_screen.get_popup().get_target_choices().size(), PlayerState.ELEMENTS.size())
	_screen.get_popup().get_target_button("tide").pressed.emit()
	assert_eq(_screen.get_popup().get_target(), "tide")
	_screen.get_popup().get_buy_button().pressed.emit()
	assert_eq(_state.get_essence("tide"), _shop.items()[1]["amount"])


func test_the_packs_stop_at_the_stock_and_closing_changes_nothing() -> void:
	await _open(1000)
	var before := _state.to_dict()
	_screen.tap("gold_pack")
	var sheet := _screen.get_popup()
	assert_eq(sheet.get_target_choices(), [] as Array[String])
	for i in 10:
		sheet.step(1)
	assert_eq(sheet.get_packs(), 5)
	assert_true(sheet.get_step_button(1).disabled)
	sheet.close()
	assert_eq(_state.to_dict(), before)


func test_too_poor_and_sold_out_tiles_cannot_be_bought() -> void:
	await _open(0)
	assert_true(_screen.get_tile("gold_pack").disabled)
	var price: Control = _screen._tiles["gold_pack"]["price"]
	assert_eq(price.get_theme_color(&"default_color"), UiPalette.DANGER, "the missing price is red")
	_screen.tap("gold_pack")
	assert_false(_screen.get_popup().visible)
	await _open(500)
	_screen.tap("gold_pack")
	for i in 4:
		_screen.get_popup().step(1)
	_screen.get_popup().get_buy_button().pressed.emit()
	assert_true(_screen.get_tile("gold_pack").disabled)
	assert_true(_screen.is_sold_out("gold_pack"))
	assert_string_contains(_screen.get_tile_text("gold_pack"), "0 sur 5")


func test_the_help_explains_the_shop() -> void:
	await _open()
	_screen.get_help_button().pressed.emit()
	assert_true(InfoTooltip.is_open())
	InfoTooltip.close_open()


func test_the_tiles_fit_above_the_bar_without_scrolling() -> void:
	await _open()
	await wait_process_frames(2)
	var bar: float = _main.get_nav_bar().get_global_rect().position.y
	var area := Rect2(_main.global_position, Vector2(360, 640))
	for item in _shop.items():
		var tile := _screen.get_tile(item["id"]).get_global_rect()
		assert_true(area.encloses(tile), item["id"])
		assert_lte(tile.end.y, bar, item["id"])
		assert_gte(tile.size.y, 48.0)
		var inner := tile.grow(-2.0)
		for part: Control in _screen.get_tile(item["id"]).find_children("*", "Control", true, false):
			assert_true(inner.encloses(part.get_global_rect()), "%s %s" % [item["id"], part.get_class()])


func test_back_closes_the_sheet_before_leaving_the_shop() -> void:
	await _open()
	_screen.tap("gold_pack")
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_screen.get_popup().visible)
	assert_true(_screen.visible)
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_screen.visible)


func test_the_sheet_stays_on_screen_with_a_long_name_and_big_touch_targets() -> void:
	await _open()
	_screen.tap("fragments_pack")
	await wait_process_frames(3)
	var area := Rect2(_main.global_position, Vector2(360, 640))
	var sheet := _screen.get_popup()
	for button: Button in [sheet.get_buy_button(), sheet.get_step_button(-1), sheet.get_step_button(1),
			sheet.get_target_button("ember_fox")]:
		assert_true(area.encloses(button.get_global_rect()), button.text)
		assert_gte(button.size.y, 44.0)
		assert_gte(button.size.x, 44.0)


func test_the_stall_and_its_merchant_load_with_the_shop_only() -> void:
	var screen := CatchUpScreen.new()
	screen.hide()
	add_child_autofree(screen)
	screen.setup(DataLoader.new())
	assert_false(screen.get_stall().is_loaded())
	screen.show()
	assert_true(screen.get_stall().is_loaded())
