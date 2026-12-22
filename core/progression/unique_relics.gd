class_name UniqueRelics
extends RefCounted
## The unique relics (E13-8, GDD §6), from `unique_relics.csv`: one fixed effect each, bought once
## with Mist Shards, worn in a relic slot (`PlayerState.equip_unique`). The effects are the unit
## bonuses of `Lineages`, applied by the combat engine with the cause "relic".

const EFFECTS: Array[String] = [Lineages.START_SHIELD, Lineages.START_ENERGY, Lineages.LIFESTEAL,
		Lineages.HEAL_BONUS, Lineages.CANCEL_FIRST_HIT, Lineages.DODGE_FIRST_CONTROL,
		Lineages.FIRST_ULTIMATE_DISCOUNT]
const CURRENCY := "mist_shards"

var _items := {}  # id -> row, in file order


## `table` is the DataLoader "unique_relics" table. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary) -> void:
	for id: String in table:
		var row: Dictionary = table[id]
		if not row["element"] in PlayerState.ELEMENTS or not row["effect"] in EFFECTS \
				or row["value"] <= 0.0 or row["price"] <= 0:
			loader.errors.append("unique_relics: %s: unknown element or effect, or value and price not above 0" % id)
		else:
			_items[id] = row


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> UniqueRelics:
	return UniqueRelics.new(loader, loader.load_table("unique_relics", data_dir))


## Every unique relic: {id, element, effect, value, price}, in file order.
func items() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row: Dictionary in _items.values():
		result.append(row.duplicate())
	return result


func has(id: String) -> bool:
	return _items.has(id)


## effect -> value of the unique relics among `relics` (the C3 / C1 array of slots).
func effects_of(relics: Array) -> Dictionary:
	var effects := {}
	for relic: Variant in relics:
		if relic is Dictionary and _items.has(relic.get("unique")):
			var row: Dictionary = _items[relic["unique"]]
			effects[row["effect"]] = row["value"]
	return effects


## Buys `id` with Mist Shards. Returns the reasons it was refused; nothing changes unless empty.
func buy(state: PlayerState, id: String, now: int) -> PackedStringArray:
	if not _items.has(id):
		return PackedStringArray(["unknown unique relic \"%s\"" % id])
	if id in state.get_uniques():
		return PackedStringArray(["\"%s\" is already owned" % id])
	var price: int = _items[id]["price"]
	if state.get_currency(CURRENCY) < price:
		return PackedStringArray(["not enough Mist Shards: %d of %d" % [state.get_currency(CURRENCY), price]])
	state.batch(func() -> void:
		state.spend_currency(CURRENCY, price, now)
		state.add_unique(id, now))
	return PackedStringArray()
