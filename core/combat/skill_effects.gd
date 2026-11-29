class_name SkillEffects
extends RefCounted
## The effects of every skill, from the core-internal `skill_effects.csv` (contract C2 §5). A skill
## may have several rows; they apply in file order. Invalid rows are skipped and reported to
## `DataLoader.errors`.
##
## Columns:
## - `trigger`: `cast` for an ultimate; for a passive, `start` (start of the fight) or `attack`
##   (each basic attack of its owner).
## - `type`: see TYPES.
## - `side`, `shape`: who is affected (C2 values); empty = the skill's own in `skills.csv`.
## - `value`: share of the caster's ATK for damage, heal and shield; energy points for energy_drain;
##   unused by stun and taunt.
## - `duration`: seconds, stun and taunt only.

const DAMAGE := "damage"
const HEAL := "heal"
const SHIELD := "shield"
const STUN := "stun"
const TAUNT := "taunt"
const ENERGY_DRAIN := "energy_drain"

const TYPES: Array[String] = [DAMAGE, HEAL, SHIELD, STUN, TAUNT, ENERGY_DRAIN]
const STATUS_TYPES: Array[String] = [STUN, TAUNT]
## Allowed triggers by skill kind.
const TRIGGERS := {"ultimate": ["cast"], "passive": ["start", "attack"]}
const SIDES: Array[String] = ["enemy", "ally"]

var _rows := {}  # skill id -> Array of rows


func _init(loader: DataLoader, effects: Dictionary, skills: Dictionary) -> void:
	for id: String in effects:
		var row: Dictionary = effects[id].duplicate()
		var problem := _resolve(row, skills)
		if problem != "":
			loader.errors.append("skill_effects: %s: %s" % [id, problem])
			continue
		if not _rows.has(row["skill_id"]):
			_rows[row["skill_id"]] = []
		_rows[row["skill_id"]].append(row)


## The effect rows of `skill_id` for `trigger`, with `side` and `shape` filled in.
func rows(skill_id: String, trigger: String) -> Array:
	return _rows.get(skill_id, []).filter(
			func(row: Dictionary) -> bool: return row["trigger"] == trigger)


## Fills the empty `side` and `shape` of `row`. Returns the problem of the row, or "".
static func _resolve(row: Dictionary, skills: Dictionary) -> String:
	if not skills.has(row["skill_id"]):
		return "unknown skill \"%s\"" % row["skill_id"]
	var skill: Dictionary = skills[row["skill_id"]]
	if not row["trigger"] in TRIGGERS.get(skill["kind"], []):
		return "trigger \"%s\" is not allowed for this skill" % row["trigger"]
	if not row["type"] in TYPES:
		return "unknown type \"%s\"" % row["type"]
	for key: String in ["side", "shape"]:
		if row[key] == "":
			row[key] = skill[key]
	if not row["side"] in SIDES:
		return "unknown side \"%s\"" % row["side"]
	if not row["shape"] in Grid.SHAPES:
		return "unknown shape \"%s\"" % row["shape"]
	if row["type"] in STATUS_TYPES:
		if row["duration"] <= 0.0:
			return "duration must be > 0"
	elif row["value"] <= 0.0:
		return "value must be > 0"
	return ""
