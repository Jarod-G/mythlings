class_name Outfits
extends RefCounted
## The outfits of the Conteur (#1015): bought once, worn for free, looks only. Ids, prices and order
## come from `outfits.csv`. An action returns its errors and changes nothing unless the list is empty.

var _outfits: Dictionary


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Outfits:
	var rules := Outfits.new()
	rules._outfits = loader.load_table("outfits", data_dir)
	return rules


## Every outfit, in the order of the market.
func ids() -> PackedStringArray:
	var result: Array = _outfits.keys()
	result.sort_custom(
			func(a: String, b: String) -> bool: return _outfits[a]["order"] < _outfits[b]["order"])
	return PackedStringArray(result)


## {currency: amount}, {} for an unknown outfit.
func price(id: String) -> Dictionary:
	if not _outfits.has(id):
		return {}
	return {_outfits[id]["currency"]: _outfits[id]["price"]}


## The outfit to draw: the base one for an id this game does not know.
func worn(state: PlayerState) -> String:
	var id := state.get_outfit()
	return id if _outfits.has(id) else PlayerState.BASE_OUTFIT


func buy(state: PlayerState, id: String, now: int) -> PackedStringArray:
	if not _outfits.has(id):
		return PackedStringArray(["unknown outfit \"%s\"" % id])
	if id in state.get_outfits():
		return PackedStringArray(["outfit \"%s\" is already owned" % id])
	var currency: String = _outfits[id]["currency"]
	var cost: int = _outfits[id]["price"]
	if state.get_currency(currency) < cost:
		return PackedStringArray(
				["not enough %s: %d of %d" % [currency, state.get_currency(currency), cost]])
	state.batch(func() -> void:
		state.spend_currency(currency, cost, now)
		state.add_outfit(id, now))
	return PackedStringArray()


func wear(state: PlayerState, id: String, now: int) -> PackedStringArray:
	if not _outfits.has(id) or not state.set_outfit(id, now):
		return PackedStringArray(["outfit \"%s\" is not owned" % id])
	return PackedStringArray()
