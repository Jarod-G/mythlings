class_name MonsterCatalog
extends RefCounted
## Every MonsterDef, built from the tables loaded by DataLoader. Invalid rows are skipped and
## every problem goes to `DataLoader.errors`: the catalog never crashes on bad data.

## balance.csv ids of the power budget weights (GDD §7), by stat.
const BUDGET_WEIGHT_IDS := {
	"hp": "budget_weight_hp",
	"atk": "budget_weight_atk",
	"def": "budget_weight_def",
	"spd": "budget_weight_spd",
}
const ENERGY_MAX_ID := "energy_max"

## Per-stat weights of the power budget, for MonsterDef.budget_without_kit().
var budget_weights := {}
## Energy needed to fire the ultimate (balance.csv).
var energy_max := 0

var _loader: DataLoader
var _defs := {}  # id -> MonsterDef


func _init(loader: DataLoader, monsters: Dictionary, skills: Dictionary, balance: Dictionary) -> void:
	_loader = loader
	for stat: String in BUDGET_WEIGHT_IDS:
		budget_weights[stat] = _balance_value(balance, BUDGET_WEIGHT_IDS[stat])
	energy_max = int(_balance_value(balance, ENERGY_MAX_ID))
	for id: String in monsters:
		var row: Dictionary = monsters[id]
		if _check_row(row, skills):
			_defs[id] = MonsterDef.new(row)


## Loads monsters, skills and balance from `data_dir` and builds the catalog.
static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> MonsterCatalog:
	return MonsterCatalog.new(loader,
			loader.load_table("monsters", data_dir),
			loader.load_table("skills", data_dir),
			loader.load_table("balance", data_dir))


func has(id: String) -> bool:
	return _defs.has(id)


## The definition of `id`, or null (and an error in DataLoader.errors) if it is unknown.
func get_def(id: String) -> MonsterDef:
	if not _defs.has(id):
		_loader.errors.append("monsters: unknown monster id \"%s\"" % id)
		return null
	return _defs[id]


## The ids in the order of `monsters.csv`, which only grows at its end.
func ids_in_file_order() -> PackedStringArray:
	return PackedStringArray(_defs.keys())


func ids() -> PackedStringArray:
	var result := PackedStringArray(_defs.keys())
	result.sort()
	return result


func _check_row(row: Dictionary, skills: Dictionary) -> bool:
	var id: String = row["id"]
	var problems: PackedStringArray = []
	for check: Array in [["element", MonsterDef.ELEMENTS], ["rarity", MonsterDef.RARITIES],
			["lineage", MonsterDef.LINEAGES], ["role", MonsterDef.ROLES]]:
		if not row[check[0]] in check[1]:
			problems.append("unknown %s \"%s\"" % [check[0], row[check[0]]])
	if row["hp"] <= 0 or row["spd"] <= 0 or row["atk"] < 0 or row["def"] < 0:
		problems.append("hp and spd must be > 0, atk and def >= 0")
	for kit: Array in [["passive_id", "passive"], ["ultimate_id", "ultimate"]]:
		var skill_id: String = row[kit[0]]
		if not skills.has(skill_id):
			problems.append("%s \"%s\" is not in skills.csv" % [kit[0], skill_id])
		elif skills[skill_id]["kind"] != kit[1]:
			problems.append("%s \"%s\" is not a %s" % [kit[0], skill_id, kit[1]])
	for problem in problems:
		_loader.errors.append("monsters: %s: %s" % [id, problem])
	return problems.is_empty()


func _balance_value(balance: Dictionary, id: String) -> float:
	if not balance.has(id):
		_loader.errors.append("balance: missing value \"%s\"" % id)
		return 0.0
	return balance[id]["value"]
