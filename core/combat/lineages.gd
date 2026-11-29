class_name Lineages
extends RefCounted
## Lineage synergies (E1-7, GDD §4) from `lineages.csv`: a row gives one `effect` to every monster
## of a `lineage` once its team holds `count` of them. Rows add up, so the bonus at 2 stays active
## at 4. CombatEngine applies them. Invalid rows are skipped and reported to `DataLoader.errors`.
##
## Effects and the meaning of `value`:
## - `attack_per_member`: ATK share per living member; `attack_cap`: its maximum.
## - `shared_target`: members attack the same enemy (flag).
## - `start_shield`: share of max HP; `shield_recharge`: share of the time limit at which that shield
##   is refilled.
## - `cancel_first_hit`, `dodge_first_control`: flags.
## - `heal_bonus`: share added to the member's heals; `overheal_shield`: share of the excess heal
##   turned into shield.
## - `start_energy`: energy points; `first_ultimate_discount`: share off the first ultimate.
## - `lifesteal`: share of the damage dealt; `enemy_heal_cut`: share of enemy heals removed per
##   living member; `enemy_heal_cut_cap`: its maximum.

const ATTACK_PER_MEMBER := "attack_per_member"
const ATTACK_CAP := "attack_cap"
const SHARED_TARGET := "shared_target"
const START_SHIELD := "start_shield"
const SHIELD_RECHARGE := "shield_recharge"
const CANCEL_FIRST_HIT := "cancel_first_hit"
const DODGE_FIRST_CONTROL := "dodge_first_control"
const HEAL_BONUS := "heal_bonus"
const OVERHEAL_SHIELD := "overheal_shield"
const START_ENERGY := "start_energy"
const FIRST_ULTIMATE_DISCOUNT := "first_ultimate_discount"
const LIFESTEAL := "lifesteal"
const ENEMY_HEAL_CUT := "enemy_heal_cut"
const ENEMY_HEAL_CUT_CAP := "enemy_heal_cut_cap"

const EFFECTS: Array[String] = [
	ATTACK_PER_MEMBER, ATTACK_CAP, SHARED_TARGET, START_SHIELD, SHIELD_RECHARGE, CANCEL_FIRST_HIT,
	DODGE_FIRST_CONTROL, HEAL_BONUS, OVERHEAL_SHIELD, START_ENERGY, FIRST_ULTIMATE_DISCOUNT,
	LIFESTEAL, ENEMY_HEAL_CUT, ENEMY_HEAL_CUT_CAP,
]

var _rows: Array[Dictionary] = []


## `table` is the DataLoader "lineages" table; an empty one means no synergy at all.
func _init(loader: DataLoader, table: Dictionary) -> void:
	for id: String in table:
		var row: Dictionary = table[id]
		var problem := ""
		if not row["lineage"] in MonsterDef.LINEAGES:
			problem = "unknown lineage \"%s\"" % row["lineage"]
		elif not row["effect"] in EFFECTS:
			problem = "unknown effect \"%s\"" % row["effect"]
		elif row["count"] < 1:
			problem = "count must be >= 1"
		elif row["value"] <= 0.0:
			problem = "value must be > 0"
		if problem == "":
			_rows.append(row)
		else:
			loader.errors.append("lineages: %s: %s" % [id, problem])


## effect -> value for a monster of `lineage` in a team holding `members` of that lineage.
func bonuses(lineage: String, members: int) -> Dictionary:
	var result := {}
	for row in _rows:
		if row["lineage"] == lineage and row["count"] <= members:
			result[row["effect"]] = row["value"]
	return result
