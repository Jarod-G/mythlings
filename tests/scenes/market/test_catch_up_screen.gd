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
		assert_string_contains(text, "%d/%d" % [item["weekly_limit"], item["weekly_limit"]])
		assert_string_contains(text, str(item["price"]))
		assert_false(_screen.is_sold_out(item["id"]))
	assert_eq(_screen.get_tile("gold_pack").get_parent().columns, 2, "a grid of tiles")


func test_a_pack_for_a_monster_asks_for_it_in_a_sheet_then_confirms_and_pays() -> void:
	await _open()
	var item: Dictionary = _shop.items()[0]
	_screen.tap("fragments_pack")
	assert_eq(_screen.get_popup().get_title_text(), tr("ui.shop.pick_monster"))
	assert_eq(_screen.get_target_choices(), ["ember_fox"] as Array[String])
	assert_not_null(_screen.get_target_button("ember_fox").get_child(1), "its portrait")
	_screen.get_target_button("ember_fox").pressed.emit()
	assert_eq(_screen.get_popup().get_title_text(), tr("ui.shop.confirm_title"))
	assert_string_contains(_screen.get_popup().get_body_text(), "%d" % item["price"])
	assert_string_contains(_screen.get_popup().get_body_text(), tr("monster.ember_fox.name"))
	assert_eq(_state.get_currency("scales"), 500, "nothing is paid before the confirmation")
	_screen.get_popup().get_button(1).pressed.emit()
	assert_eq(_state.get_fragments("ember_fox"), item["amount"])
	assert_eq(_state.get_currency("scales"), 500 - item["price"])
	assert_eq(_screen.get_message_text(), "", "the pop says it, not the status line")
	assert_true(_screen.get_popup().visible, "the reward pop")
	assert_is(_screen.get_popup().get_content(), TextureRect, "with the goods' icon")
	assert_string_contains(_screen.get_popup().get_body_text(), "+%d" % item["amount"])
	assert_string_contains(_screen.get_tile_text("fragments_pack"), "4/5")


func test_an_element_pack_offers_the_elements() -> void:
	await _open()
	_screen.tap("essences_pack")
	assert_eq(_screen.get_popup().get_title_text(), tr("ui.shop.pick_element"))
	assert_eq(_screen.get_target_choices().size(), PlayerState.ELEMENTS.size())


func test_a_pack_without_target_goes_straight_to_the_confirmation_and_cancel_changes_nothing() -> void:
	await _open()
	var before := _state.to_dict()
	_screen.tap("gold_pack")
	assert_eq(_screen.get_popup().get_title_text(), tr("ui.shop.confirm_title"))
	_screen.get_popup().get_button(0).pressed.emit()
	assert_false(_screen.get_popup().visible)
	assert_eq(_state.to_dict(), before)


func test_too_poor_and_sold_out_tiles_cannot_be_bought() -> void:
	await _open(0)
	assert_true(_screen.get_tile("gold_pack").disabled)
	_screen.tap("gold_pack")
	assert_false(_screen.get_popup().visible)
	await _open(500)
	assert_false(_screen.get_tile("gold_pack").disabled)
	for i in 5:
		_screen.tap("gold_pack")
		_screen.get_popup().get_button(1).pressed.emit()
		_screen.get_popup().close()
	assert_true(_screen.get_tile("gold_pack").disabled)
	assert_true(_screen.is_sold_out("gold_pack"))
	assert_string_contains(_screen.get_tile_text("gold_pack"), "0/5")


func test_the_help_explains_the_shop() -> void:
	await _open()
	_screen.get_help_button().pressed.emit()
	assert_true(InfoTooltip.is_open())
	InfoTooltip.close_open()


func test_the_tiles_fit_above_the_bar() -> void:
	await _open()
	var bar: float = _main.get_nav_bar().get_global_rect().position.y
	assert_lte(_screen.get_global_rect().end.y, bar)
	assert_gte(_screen.get_tile("gold_pack").get_global_rect().size.y, 48.0)
	var area := Rect2(_main.global_position, Vector2(360, 640))
	assert_true(area.encloses(_screen.get_tile("fragments_pack").get_global_rect()))
	assert_true(area.encloses(_screen.get_tile("essences_pack").get_global_rect()))


func test_back_closes_an_open_popup_before_leaving_the_shop() -> void:
	await _open()
	_screen.tap("gold_pack")
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_screen.get_popup().visible)
	assert_true(_screen.visible)
	_main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	assert_false(_screen.visible)


func test_a_long_monster_name_is_never_cut() -> void:
	await _open()
	_screen.tap("fragments_pack")
	await wait_process_frames(3)
	var label: Label = _screen.get_target_button("ember_fox").get_child(0)
	assert_eq(label.autowrap_mode, TextServer.AUTOWRAP_WORD_SMART)
	assert_false(label.clip_text)
	assert_gte(label.size.y, 2.0 * label.get_line_height() - 1.0, "room for two lines")
	var button: Button = _screen.get_target_button("ember_fox")
	assert_true(button.get_global_rect().encloses(label.get_global_rect()),
			"%s in %s" % [label.get_global_rect(), button.get_global_rect()])
