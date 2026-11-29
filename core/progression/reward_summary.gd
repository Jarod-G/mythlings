class_name RewardSummary
extends RefCounted
## What a fight gave (E5-11): the difference between the state before and after it, plus what the
## result of the mode says (`Campaign`, `Well`, `Echo` or `Titan.fight`). Screens only show it.
##
## Entries, in display order, each with a "kind": stars / floor {value}, score {value, best},
## tier {value}, currency {id, amount}, essence {element, amount}, fragments {monster_id, amount},
## xp {monster_id, amount, from, to, cost, level, ready}, storyteller {amount, rank, rank_up},
## capture {monster_id, new, fragments}, thread {monster_id, thread, guaranteed_at}.

var _leveling: Leveling
var _capture: CaptureRules
var _catalog: MonsterCatalog


func _init(leveling: Leveling, capture: CaptureRules, catalog: MonsterCatalog) -> void:
	_leveling = leveling
	_capture = capture
	_catalog = catalog


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> RewardSummary:
	return RewardSummary.new(Leveling.load_from(loader, data_dir),
			CaptureRules.load_from(loader, data_dir), MonsterCatalog.load_from(loader, data_dir))


## The entries of one fight; [] when it gave nothing. `before` is a copy of the state taken before.
func of(before: PlayerState, after: PlayerState, result: Dictionary) -> Array:
	var entries := []
	_add_mode(entries, after, result)
	for currency in PlayerState.CURRENCIES:
		var amount := after.get_currency(currency) - before.get_currency(currency)
		if amount > 0:
			entries.append({"kind": "currency", "id": currency, "amount": amount})
	for element in PlayerState.ELEMENTS:
		var amount := after.get_essence(element) - before.get_essence(element)
		if amount > 0:
			entries.append({"kind": "essence", "element": element, "amount": amount})
	var captures: Array = result.get("captures", [result.get("capture", {})])
	var captured := captures.filter(func(c: Dictionary) -> bool: return c.get("captured", false)) \
			.map(func(c: Dictionary) -> String: return c["monster_id"])
	for id: String in after.to_dict()["fragments"]:
		var amount := after.get_fragments(id) - before.get_fragments(id)
		if amount > 0 and not id in captured:
			entries.append({"kind": "fragments", "monster_id": id, "amount": amount})
	_add_xp(entries, before, after)
	_add_storyteller(entries, before, after)
	for capture: Dictionary in captures:
		_add_capture(entries, capture)
	if before.get_titan()["tier"] < after.get_titan()["tier"]:
		entries.insert(mini(1, entries.size()),
				{"kind": "tier", "value": after.get_titan()["tier"]})
	return entries


func _add_mode(entries: Array, after: PlayerState, result: Dictionary) -> void:
	if result.get("stars", 0) > 0:
		entries.append({"kind": "stars", "value": result["stars"]})
	if result.get("won", false) and result.has("floor"):
		entries.append({"kind": "floor", "value": result["floor"]})
	if result.has("score"):
		var best: int = after.get_titan()["best"] if result.has("week") \
				else after.get_echo(result["day"])["best"]
		entries.append({"kind": "score", "value": result["score"], "best": best})


func _add_xp(entries: Array, before: PlayerState, after: PlayerState) -> void:
	for id in before.get_monster_ids():
		var old := before.get_monster(id)
		var new := after.get_monster(id)
		var amount: int = new.get("xp", 0) - old["xp"]
		if amount > 0:
			var cost := _leveling.xp_to_next(new["level"])
			entries.append({"kind": "xp", "monster_id": id, "amount": amount, "from": old["xp"],
					"to": new["xp"], "cost": cost, "level": new["level"],
					"ready": cost > 0 and new["xp"] >= cost})


func _add_storyteller(entries: Array, before: PlayerState, after: PlayerState) -> void:
	var amount := after.get_storyteller_xp() - before.get_storyteller_xp()
	for rank in range(before.get_storyteller_rank(), after.get_storyteller_rank()):
		amount += _leveling.rank_xp_to_next(rank)
	if amount > 0:
		entries.append({"kind": "storyteller", "amount": amount,
				"rank": after.get_storyteller_rank(),
				"rank_up": after.get_storyteller_rank() - before.get_storyteller_rank()})


func _add_capture(entries: Array, capture: Dictionary) -> void:
	if capture.is_empty():
		return
	var id: String = capture["monster_id"]
	if capture["captured"]:
		entries.append({"kind": "capture", "monster_id": id, "new": capture["new"],
				"fragments": capture["fragments"]})
	else:
		entries.append({"kind": "thread", "monster_id": id, "thread": capture["thread"],
				"guaranteed_at": _capture.guaranteed_at(_catalog.get_def(id).rarity)})
