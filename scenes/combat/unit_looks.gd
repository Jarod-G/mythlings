class_name UnitLooks
extends RefCounted
## What the data says about how a unit looks in a fight (E8-3): whether it pulses with an active
## lineage synergy, and whether it is a Hollow. The synergy rule is the core's `Lineages`.

static var _shared: UnitLooks

var _lineages: Lineages
var _lineage_of := {}  # monster or enemy id -> lineage
var _hollows := {}  # enemy id -> true


func _init(loader: DataLoader) -> void:
	_lineages = Lineages.new(loader, loader.load_table("lineages"))
	var monsters := loader.load_table("monsters")
	var enemies := loader.load_table("enemies")
	for table: Dictionary in [monsters, enemies]:
		for id: String in table:
			_lineage_of[id] = table[id]["lineage"]
	# Hollows are the corrupted dark versions, of the Mist element (GDD §4). Other monsters and
	# bosses of the Hollow lineage keep their own element and colors.
	for id: String in enemies:
		if enemies[id]["lineage"] == "hollow" and enemies[id]["element"] == "mist":
			_hollows[id] = true


## The looks of the game data, loaded once.
static func shared() -> UnitLooks:
	if _shared == null:
		_shared = UnitLooks.new(DataLoader.new())
	return _shared


func is_hollow(monster_id: String) -> bool:
	return _hollows.has(monster_id)


## The uids of `units` (uid -> {side, monster_id}) whose lineage has an active synergy on their
## side, counted as the engine does.
func glowing(units: Dictionary) -> Array:
	var members := {}  # [side, lineage] -> count
	for unit: Dictionary in units.values():
		var key := [unit["side"], _lineage_of.get(unit["monster_id"], "")]
		members[key] = members.get(key, 0) + 1
	return units.keys().filter(func(uid: String) -> bool:
		var lineage: String = _lineage_of.get(units[uid]["monster_id"], "")
		return not _lineages.bonuses(lineage, members[[units[uid]["side"], lineage]]).is_empty())
