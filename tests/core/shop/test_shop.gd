extends GutTest
## E13-7: the catch-up shop: Scales for packs, with a weekly limit.

## 2026-12-01, a Tuesday; the next Monday reset is 2026-12-07 03:00 UTC.
const NOW := 1796126400
const NEXT_WEEK := 1796126400 + 6 * 86400

var _loader: DataLoader
var _shop: Shop
var _state: PlayerState


func before_each() -> void:
	_loader = DataLoader.new()
	_shop = Shop.load_from(_loader)
	var data := PlayerState.new_game(NOW).to_dict()
	data["currencies"]["scales"] = 1000
	data["monsters"]["ember_fox"] = {"level": 1, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	_state = PlayerState.from_dict(data)


func _item(id: String) -> Dictionary:
	return _shop.items().filter(func(i: Dictionary) -> bool: return i["id"] == id)[0]


func test_the_data_has_a_pack_of_each_kind() -> void:
	assert_eq(_loader.errors, PackedStringArray())
	var kinds := _shop.items().map(func(i: Dictionary) -> String: return i["kind"])
	for kind in Shop.KINDS:
		assert_has(kinds, kind)


func test_fragments_go_to_the_chosen_monster_for_the_price() -> void:
	var item := _item("fragments_pack")
	watch_signals(_state)
	assert_eq(_shop.buy(_state, "fragments_pack", "ember_fox", NOW), PackedStringArray())
	assert_eq(_state.get_fragments("ember_fox"), item["amount"])
	assert_eq(_state.get_currency("scales"), 1000 - item["price"])
	assert_signal_emit_count(_state, "changed", 1)
	assert_eq(PlayerState.validate(_state.to_dict()), PackedStringArray())


func test_each_kind_delivers_its_goods() -> void:
	_shop.buy(_state, "essences_pack", "flame", NOW)
	assert_eq(_state.get_essence("flame"), _item("essences_pack")["amount"])
	_shop.buy(_state, "gold_pack", "", NOW)
	assert_eq(_state.get_currency("gold"), _item("gold_pack")["amount"])
	_shop.buy(_state, "souls_pack", "", NOW)
	assert_eq(_state.get_currency("souls"), _item("souls_pack")["amount"])


func test_a_pack_sells_out_for_the_week_and_comes_back_on_monday() -> void:
	var limit: int = _item("gold_pack")["weekly_limit"]
	for i in limit:
		assert_eq(_shop.buy(_state, "gold_pack", "", NOW), PackedStringArray())
	assert_eq(_shop.left(_state, "gold_pack", NOW), 0)
	var before := _state.to_dict()
	assert_gt(_shop.buy(_state, "gold_pack", "", NOW).size(), 0)
	assert_eq(_state.to_dict(), before)
	assert_eq(_shop.left(_state, "gold_pack", NEXT_WEEK), limit)
	assert_eq(_shop.buy(_state, "gold_pack", "", NEXT_WEEK), PackedStringArray())


func test_what_cannot_be_paid_or_aimed_changes_nothing() -> void:
	var before := _state.to_dict()
	for attempt: Array in [["nothing", ""], ["fragments_pack", "tide_sprite"],
			["fragments_pack", ""], ["essences_pack", "fire"]]:
		assert_gt(_shop.buy(_state, attempt[0], attempt[1], NOW).size(), 0, str(attempt))
	assert_eq(_state.to_dict(), before)
	var poor := _state.to_dict()
	poor["currencies"]["scales"] = 1
	_state = PlayerState.from_dict(poor)
	assert_gt(_shop.buy(_state, "gold_pack", "", NOW).size(), 0)
	assert_eq(_state.get_currency("scales"), 1)


func test_the_target_each_pack_needs() -> void:
	assert_eq(_shop.target_kind("fragments_pack"), "monster")
	assert_eq(_shop.target_kind("souls_pack"), "")
	assert_eq(_shop.target_kind("essences_pack"), "element")
	assert_eq(_shop.target_kind("gold_pack"), "")


func test_a_bad_row_is_reported_and_left_out() -> void:
	var shop := Shop.new(_loader, {
		"a": {"id": "a", "kind": "gems", "amount": 1, "price": 1, "weekly_limit": 1},
		"b": {"id": "b", "kind": "gold", "amount": 1, "price": 0, "weekly_limit": 1},
	})
	assert_eq(shop.items(), [] as Array[Dictionary])
	assert_eq(_loader.errors.size(), 2)


## #764: several packs are one change, all or nothing.
func test_several_packs_are_bought_at_once_or_not_at_all() -> void:
	var item := _item("gold_pack")
	watch_signals(_state)
	assert_eq(_shop.max_packs(_state, "gold_pack", NOW), item["weekly_limit"])
	assert_eq(_shop.buy(_state, "gold_pack", "", NOW, 3), PackedStringArray())
	assert_eq(_state.get_currency("gold"), 3 * item["amount"])
	assert_eq(_state.get_currency("scales"), 1000 - 3 * item["price"])
	assert_eq(_shop.left(_state, "gold_pack", NOW), item["weekly_limit"] - 3)
	assert_signal_emit_count(_state, "changed", 1)
	var before := _state.to_dict()
	for packs: int in [0, -1, item["weekly_limit"] - 2]:
		assert_ne(_shop.buy(_state, "gold_pack", "", NOW, packs), PackedStringArray(), str(packs))
	assert_eq(_state.to_dict(), before)


func test_the_money_limits_the_packs_of_one_purchase() -> void:
	var data := _state.to_dict()
	data["currencies"]["scales"] = _item("gold_pack")["price"] * 2 + 1
	var poor := PlayerState.from_dict(data)
	assert_eq(_shop.max_packs(poor, "gold_pack", NOW), 2)
	assert_ne(_shop.buy(poor, "gold_pack", "", NOW, 3), PackedStringArray())
	assert_eq(poor.to_dict(), data)
	assert_eq(Shop.restock_in(NOW), GameDay.next_reset(NOW, true) - NOW)
