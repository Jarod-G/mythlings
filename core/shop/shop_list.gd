class_name ShopList
extends RefCounted
## The shops the Marché tab lists (E11-11), from `shops.csv`, in order: `screen` is the screen a
## shop opens ("" while it is not built), `currency` the PlayerState currency it is paid with ("" for
## a shop that only teases). A new shop is one row, its texts `shop.<id>.name` and `.teaser`.

var _rows: Array[Dictionary] = []


## `table` is the DataLoader "shops" table. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary) -> void:
	for id: String in table:
		var row: Dictionary = table[id]
		if row["currency"] != "" and not row["currency"] in PlayerState.CURRENCIES:
			loader.errors.append("shops: %s: unknown currency \"%s\"" % [id, row["currency"]])
		else:
			_rows.append(row)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> ShopList:
	return ShopList.new(loader, loader.load_table("shops", data_dir))


## Every shop: {id, screen, currency, open (its screen is built)}.
func shops() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row in _rows:
		result.append({"id": row["id"], "screen": row["screen"], "currency": row["currency"],
				"open": row["screen"] != ""})
	return result


## The currencies the shops are paid with, each once, in shop order.
func currencies() -> PackedStringArray:
	var result := PackedStringArray()
	for row in _rows:
		if row["currency"] != "" and not row["currency"] in result:
			result.append(row["currency"])
	return result
