class_name SkillInfo
extends RefCounted
## What a skill card shows (E10-22), read from the skill data: its kind, who it targets, the energy
## an ultimate takes and the numbers of its effects.

const PASSIVE := "passive"
const ULTIMATE := "ultimate"

var _skills: Dictionary
var _effects: SkillEffects
var _energy := 0


func _init(loader: DataLoader, skills: Dictionary, effects: Dictionary,
		balance: Dictionary) -> void:
	_skills = skills
	_effects = SkillEffects.new(loader, effects, skills)
	_energy = int(balance.get("energy_max", {}).get("value", 0))


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> SkillInfo:
	return SkillInfo.new(loader, loader.load_table("skills", data_dir),
			loader.load_table("skill_effects", data_dir), loader.load_table("balance", data_dir))


## {} for an unknown skill, else {kind, side, shape, energy (0 for a passive), effects: [{type,
## amount, trigger}]}, `amount` being a percentage of ATK for damage, heal and shield, energy points
## for a drain and seconds for a stun or a taunt.
func describe(skill_id: String) -> Dictionary:
	if not _skills.has(skill_id):
		return {}
	var skill: Dictionary = _skills[skill_id]
	var kind: String = skill["kind"]
	var effects := []
	for trigger: String in SkillEffects.TRIGGERS.get(kind, []):
		for row: Dictionary in _effects.rows(skill_id, trigger):
			effects.append({"type": row["type"], "amount": _amount(row), "trigger": trigger})
	return {"kind": kind, "side": skill["side"], "shape": skill["shape"],
			"energy": _energy if kind == ULTIMATE else 0, "effects": effects}


static func _amount(row: Dictionary) -> float:
	if row["type"] in SkillEffects.STATUS_TYPES:
		return row["duration"]
	if row["type"] == SkillEffects.ENERGY_DRAIN:
		return row["value"]
	return roundf(row["value"] * 100.0)
