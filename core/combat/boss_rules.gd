class_name BossRules
extends RefCounted
## What a boss fight of C1 version 4 adds (E6-7b, GDD §2): the phases of the Titans
## (`titans.csv`, `boss_phases.csv`) and the Mist affix of the week (`affixes.csv`). Effects named
## `boss_*` raise the Titan; `player_*` ones weaken the player's team. CombatEngine applies them.

const BOSS_ATK := "boss_atk"
const BOSS_DEF := "boss_def"
const BOSS_SPD := "boss_spd"
## Share of max HP as a shield at the start.
const BOSS_SHIELD := "boss_shield"
## Share of max HP healed every `affix_regen_seconds`.
const BOSS_REGEN := "boss_regen"
const STUN_IMMUNE := "boss_stun_immune"
## Share removed from the heals received, and from the energy gained.
const PLAYER_HEAL_CUT := "player_heal_cut"
const PLAYER_ENERGY_CUT := "player_energy_cut"
const EFFECTS: Array[String] = [BOSS_ATK, BOSS_DEF, BOSS_SPD, BOSS_SHIELD, BOSS_REGEN,
		STUN_IMMUNE, PLAYER_HEAL_CUT, PLAYER_ENERGY_CUT]
const PHASE_EFFECTS: Array[String] = [BOSS_ATK, BOSS_DEF, BOSS_SPD]
const CAP_ID := "affix_bonus_cap"
const REGEN_ID := "affix_regen_seconds"

var regen_seconds := 0.0

var _titans := {}
var _affixes := {}  # id -> row
var _phases: Array = []  # rows, by phase


## `tables` holds "titans", "boss_phases", "affixes" and "balance". Invalid rows go to
## `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var balance: Dictionary = tables.get("balance", {})
	var cap: float = balance.get(CAP_ID, {}).get("value", 0.0)
	regen_seconds = balance.get(REGEN_ID, {}).get("value", 0.0)
	_titans = tables.get("titans", {})
	for row: Dictionary in tables.get("affixes", {}).values():
		var value: float = row["value"]
		if not row["effect"] in EFFECTS or value <= 0.0 \
				or (row["effect"] != STUN_IMMUNE and value > cap):
			loader.errors.append("affixes: invalid affix \"%s\"" % row["id"])
			continue
		_affixes[row["id"]] = row
	var threshold := 1.0
	for row: Dictionary in tables.get("boss_phases", {}).values():
		if row["phase"] != _phases.size() + 2 or row["phase"] > CombatLogValidator.PHASE_MAX \
				or row["threshold"] <= 0.0 or row["threshold"] >= threshold \
				or not row["effect"] in PHASE_EFFECTS or row["value"] <= 0.0 or row["value"] > cap:
			loader.errors.append("boss_phases: invalid phase \"%s\"" % row["id"])
			break
		threshold = row["threshold"]
		_phases.append(row)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> BossRules:
	var tables := {}
	for table: String in ["titans", "boss_phases", "affixes", "balance"]:
		tables[table] = loader.load_table(table, data_dir)
	return BossRules.new(loader, tables)


func is_titan(monster_id: String) -> bool:
	return _titans.has(monster_id)


## Affix ids, in rotation order.
func affix_ids() -> PackedStringArray:
	return PackedStringArray(_affixes.keys())


## {id, effect, value}, {} if unknown.
func affix(id: String) -> Dictionary:
	return _affixes.get(id, {}).duplicate()


## The phases after the first, in order: [{id, phase, threshold (HP share), effect, value}].
func phases() -> Array:
	return _phases.duplicate(true)
