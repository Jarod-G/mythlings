extends GutTest
## E11-11: the shops of `shops.csv`.

var _loader: DataLoader


func before_each() -> void:
	_loader = DataLoader.new()


func test_the_data_lists_the_shops_in_order() -> void:
	var list := ShopList.load_from(_loader)
	assert_eq(_loader.errors, PackedStringArray())
	var ids: Array = list.shops().map(func(s: Dictionary) -> String: return s["id"])
	assert_eq(ids, ["catch_up", "unique_relics", "season"])


func test_a_shop_without_a_screen_is_not_open() -> void:
	for shop: Dictionary in ShopList.load_from(_loader).shops():
		assert_eq(shop["open"], shop["screen"] != "", shop["id"])


func test_currencies_are_listed_once_each() -> void:
	assert_eq(ShopList.load_from(_loader).currencies(), PackedStringArray(["scales", "mist_shards"]))


func test_a_bad_currency_is_reported_and_left_out() -> void:
	var list := ShopList.new(_loader, {"a": {"id": "a", "screen": "", "currency": "pearls"},
			"b": {"id": "b", "screen": "x", "currency": "gold"}})
	assert_eq(_loader.errors.size(), 1)
	assert_eq(list.shops().size(), 1)
	assert_true(list.shops()[0]["open"])
