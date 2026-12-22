class_name Shop
extends RefCounted
## The catch-up shop (E13-7, GDD §6): Scales buy fragments, essences, gold and Souls from `shop.csv`,
## each pack with a limit per ISO week (the Titan's week, reset Monday 04:00 Paris). The purchase
## is one change of the state: the price, the goods and the count.

const KINDS: Array[String] = ["fragments", "essences", "gold", "souls"]
## Kinds that need a monster of the player.
const MONSTER_KINDS: Array[String] = ["fragments"]

var _items: Array[Dictionary] = []


## `table` is the DataLoader "shop" table. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, table: Dictionary) -> void:
	for id: String in table:
		var row: Dictionary = table[id]
		if not row["kind"] in KINDS or row["amount"] <= 0 or row["price"] <= 0 \
				or row["weekly_limit"] <= 0:
			loader.errors.append("shop: %s: unknown kind, or amount, price and limit not above 0" % id)
		else:
			_items.append(row)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Shop:
	return Shop.new(loader, loader.load_table("shop", data_dir))


## Every pack: {id, kind, amount, price, weekly_limit}, in file order.
func items() -> Array[Dictionary]:
	return _items.duplicate(true)


## The ISO week of the instant `now`, as the weekly limits count it.
static func week_of(now: int) -> String:
	return Titan.week_of(GameDay.of(now))


## Packs of `item_id` still on sale in the week of `now` (0 for an unknown id).
func left(state: PlayerState, item_id: String, now: int) -> int:
	var item := _item(item_id)
	if item.is_empty():
		return 0
	return maxi(item["weekly_limit"] - state.get_shop_bought(week_of(now)).get(item_id, 0), 0)


## What `target` must be for the pack: "monster" (an owned monster id), "element" or "" (none).
func target_kind(item_id: String) -> String:
	var kind: String = _item(item_id).get("kind", "")
	if kind in MONSTER_KINDS:
		return "monster"
	return "element" if kind == "essences" else ""


## The most packs of `item_id` one purchase may take now: the stock left and what the Scales pay.
func max_packs(state: PlayerState, item_id: String, now: int) -> int:
	var item := _item(item_id)
	if item.is_empty():
		return 0
	return mini(left(state, item_id, now), state.get_currency("scales") / int(item["price"]))


## Seconds before the stock is full again.
static func restock_in(now: int) -> int:
	return GameDay.next_reset(now, true) - now


## Buys `packs` packs of `item_id` for `target`, all or none. Returns the reasons it was refused;
## nothing changes unless the list is empty.
func buy(state: PlayerState, item_id: String, target: String, now: int,
		packs := 1) -> PackedStringArray:
	var item := _item(item_id)
	if item.is_empty():
		return PackedStringArray(["unknown item \"%s\"" % item_id])
	var errors: PackedStringArray = []
	match target_kind(item_id):
		"monster":
			if not state.owns(target):
				errors.append("\"%s\" is not owned" % target)
		"element":
			if not target in PlayerState.ELEMENTS:
				errors.append("\"%s\" is not an element" % target)
	if packs < 1:
		errors.append("at least one pack")
	if left(state, item_id, now) < maxi(packs, 1):
		errors.append("sold out this week")
	var price: int = item["price"] * maxi(packs, 1)
	if state.get_currency("scales") < price:
		errors.append("not enough scales: %d of %d" % [state.get_currency("scales"), price])
	if not errors.is_empty():
		return errors
	state.batch(func() -> void:
		state.spend_currency("scales", price, now)
		_deliver(state, item, target, item["amount"] * packs, now)
		state.record_shop_purchase(week_of(now), item_id, packs, now))
	return errors


func _deliver(state: PlayerState, item: Dictionary, target: String, amount: int,
		now: int) -> void:
	match item["kind"]:
		"fragments":
			state.add_fragments(target, amount, now)
		"essences":
			state.add_essence(target, amount, now)
		"gold":
			state.add_currency("gold", amount, now)
		"souls":
			state.add_currency("souls", amount, now)


func _item(item_id: String) -> Dictionary:
	for item in _items:
		if item["id"] == item_id:
			return item
	return {}
