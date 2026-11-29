class_name MonsterDef
extends RefCounted
## A monster's definition: one row of `monsters.csv` (contract C2), never changed during a fight.
## The changing combat state lives in CombatUnit.

## Closed value sets of contract C2 §2.
const ELEMENTS: Array[String] = ["flame", "tide", "sylve", "rock", "storm", "frost", "light", "mist"]
const RARITIES: Array[String] = ["common", "rare", "epic", "legendary"]
const LINEAGES: Array[String] = ["totem_beast", "colossus", "wandering_spirit", "sylph", "drac", "hollow"]
const ROLES: Array[String] = ["guardian", "blade", "arcanist", "support", "binder", "stalker"]

var id: String
var element: String
var rarity: String
var lineage: String
var role: String
var hp: int
var atk: int
var def: int
var spd: int
var passive_id: String
var ultimate_id: String
## From `enemies.csv`; always false for the player's monsters.
var is_boss := false


func _init(row: Dictionary) -> void:
	id = row["id"]
	element = row["element"]
	rarity = row["rarity"]
	lineage = row["lineage"]
	role = row["role"]
	hp = row["hp"]
	atk = row["atk"]
	def = row["def"]
	spd = row["spd"]
	passive_id = row["passive_id"]
	ultimate_id = row["ultimate_id"]
	is_boss = row.get("is_boss", false)


## Power budget without the kit (GDD §7). `weights` holds the per-stat weights read from
## `balance.csv` by MonsterCatalog: {"hp", "atk", "def", "spd"} -> float.
func budget_without_kit(weights: Dictionary) -> float:
	return hp * weights["hp"] + atk * weights["atk"] + def * weights["def"] + spd * weights["spd"]


## A definition from an `enemies.csv` row (contract C2): enemies have no rarity and no kit, so
## they never cast an ultimate.
static func from_enemy(row: Dictionary) -> MonsterDef:
	var full := row.duplicate()
	full["rarity"] = ""
	full["passive_id"] = ""
	full["ultimate_id"] = ""
	return MonsterDef.new(full)


func has_ultimate() -> bool:
	return ultimate_id != ""


## A copy with HP, ATK and DEF raised by `growth` (share of the level 1 stat) per level above 1.
## SPD does not change with the level.
func at_level(level: int, growth: float) -> MonsterDef:
	var factor := 1.0 + growth * (level - 1)
	return with_stats({"hp": roundi(hp * factor), "atk": roundi(atk * factor),
			"def": roundi(def * factor), "spd": spd})


## A copy with the given "hp", "atk", "def" and "spd".
func with_stats(stats: Dictionary) -> MonsterDef:
	var row := {
		"id": id, "element": element, "rarity": rarity, "lineage": lineage, "role": role,
		"passive_id": passive_id, "ultimate_id": ultimate_id, "is_boss": is_boss,
	}
	row.merge(stats)
	return MonsterDef.new(row)
