class_name CombatLogValidator
extends RefCounted
## Checks a combat input and a combat log against contract C1
## (`docs/contracts/C1-combat-log.md`).
##
## Both methods return the list of violations; an empty list means "valid".
## The log check replays HP, shield, energy and statuses from the `spawn` events, so
## it also catches arithmetic that does not add up and statuses that never expire.

## Version of the log.
const VERSION := 1
## Accepted input versions, and the version that adds each optional unit key.
const INPUT_VERSIONS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9]
## Input version that adds the `rule` of a campaign level.
const RULE_VERSION := 9
const RULE_WIND := "wind"
const RULE_HIDDEN := "hidden"
const RULE_BRIDGE := "bridge"
const RULES: Array[String] = [RULE_WIND, RULE_HIDDEN, RULE_BRIDGE]
## Input version of a Veillée fight: the `vigil` powers and the `health` of player units.
const VIGIL_VERSION := 8
const VIGIL_EFFECTS: Array[String] = ["atk", "hp", "def", "spd", "all_stats", "start_shield",
		"start_energy", "regeneration", "crit_chance", "counter_chance", "lifesteal",
		"double_ultimate", "death_heal", "cheat_death", "death_energy", "splash", "ultimate_share",
		"burn"]
## Input version that adds the `storyteller` key (the gear bonus of each side).
const STORYTELLER_VERSION := 6
## Turns duos on (C1 §3.5).
const DUO_VERSION := 7
const STORYTELLER_STATS: Array[String] = ["atk", "hp", "def", "spd", "skill_power"]
## Unique effects of the gear, per mille except start_energy (points, at most 100).
const STORYTELLER_EFFECTS: Array[String] = ["crit_chance", "armor_pierce", "boss_damage",
	"heal_bonus", "start_shield", "regeneration", "dodge", "status_resist", "area_reduction",
	"start_energy", "first_turn_speed", "counter_chance", "energy_per_hit", "effect_duration",
	"main_element_damage"]
## Input version that allows `{"unique": id}` among the relics.
const UNIQUE_VERSION := 5
const KEY_VERSIONS := {"stars": 2, "relics": 2, "talents": 3}
## Input version that adds the `affix` key and allows `phase` events.
const BOSS_RULES_VERSION := 4
const PHASE_MAX := 3
const MODES: Array[String] = ["tower", "boss"]
const SIDES: Array[String] = ["player", "enemy"]
const UID_PREFIX := {"player": "p", "enemy": "e"}
const SOURCES: Array[String] = ["monsters", "enemies"]
const TARGET_ORDERS: Array[String] = ["closest", "weakest", "back_row", "support"]
const ULTIMATE_ORDERS: Array[String] = ["asap", "boss_below_50", "ally_below_30"]
const ROWS := 2
const COLS := 3
const PLAYER_TEAM_SIZE := 5
const TIME_EPSILON := 0.0001

const EVENT_TYPES: Array[String] = [
	"spawn", "action", "damage", "heal", "shield", "status", "energy", "ultimate", "death", "phase", "end", "duo",
	"wind", "hide", "reveal",
]
const CAUSES: Array[String] = ["basic", "ultimate", "passive", "lineage", "link", "affix", "phase", "relic", "gear", "duo", "vigil"]
const ENERGY_REASONS: Array[String] = [
	"basic_attack", "hit_taken", "ultimate_cast", "drain", "skill", "passive", "lineage",
	"affix", "phase", "relic", "gear", "duo", "vigil",
]
const EFFECTIVENESS: Array[String] = ["advantage", "neutral", "disadvantage"]
const STATUSES: Array[String] = ["stun", "slow", "taunt"]
const STATUS_OPS: Array[String] = ["apply", "remove"]
const WINNERS: Array[String] = ["player", "enemy", "none"]
const END_REASONS: Array[String] = ["all_ko", "time_limit", "scoring_end"]

## Extra keys each event type must carry, on top of `t`, `type`, `actor`, `targets`.
const REQUIRED_KEYS := {
	"wind": [],
	"hide": [],
	"reveal": [],
	"spawn": ["monster_id", "level", "hp", "max_hp", "energy", "max_energy", "shield"],
	"action": [],
	"ultimate": ["skill_id"],
	"damage": ["cause", "amount", "absorbed", "hp", "shield", "effectiveness"],
	"heal": ["cause", "amount", "hp"],
	"shield": ["cause", "amount", "shield"],
	"status": ["cause", "status", "op"],
	"energy": ["reason", "delta", "energy"],
	"death": ["by"],
	"phase": ["phase"],
	"end": ["winner", "reason", "duration"],
	"duo": ["link_id", "partner"],
}


## The version of a new game input: the latest rules (duos). `_team` and `_base` are the lowest
## version its keys need, all below it.
static func input_version(_team: Array, _base: int) -> int:
	return DUO_VERSION


## Puts the player's `bonus` (PlayerState.get_storyteller_bonus) in `input`; nothing when empty.
static func add_storyteller(input: Dictionary, bonus: Dictionary) -> void:
	if not bonus.is_empty():
		input["storyteller"] = {"player": bonus}
		input["version"] = maxi(input["version"], STORYTELLER_VERSION)


func validate_input(input: Dictionary) -> PackedStringArray:
	var errors: PackedStringArray = []
	var version: Variant = input.get("version")
	var known: bool = _is_integer(version) and int(version) in INPUT_VERSIONS
	if not known:
		errors.append("input: version must be one of %s" % [INPUT_VERSIONS])
	if not input.get("mode") in MODES:
		errors.append("input: unknown mode %s" % str(input.get("mode")))
	if not _is_integer(input.get("seed")):
		errors.append("input: seed must be an integer")
	if input.has("affix"):
		var affix: Variant = input["affix"]
		if not known or int(version) < BOSS_RULES_VERSION or input.get("mode") != "boss" \
				or not affix is String or affix == "":
			errors.append("input: affix is an id, in a version %d boss fight only" % BOSS_RULES_VERSION)
	if input.has("storyteller"):
		if not known or int(version) < STORYTELLER_VERSION:
			errors.append("input: storyteller needs version %d" % STORYTELLER_VERSION)
		_validate_storyteller(errors, input["storyteller"])
	var bridge := 0  # the most player units a bridge takes, 0 without one
	if input.has("rule"):
		var rule: Variant = input["rule"]
		if not known or int(version) < RULE_VERSION or not rule is Dictionary \
				or not rule.get("id") in RULES or not _is_integer_in(rule.get("value"), 1, 60):
			errors.append("input: a rule is {id, value}, from version %d" % RULE_VERSION)
		elif rule["id"] == RULE_BRIDGE:
			bridge = mini(int(rule["value"]), PLAYER_TEAM_SIZE)
	if input.has("vigil"):
		if not known or int(version) < VIGIL_VERSION:
			errors.append("input: vigil needs version %d" % VIGIL_VERSION)
		_validate_vigil(errors, input["vigil"])
	var teams: Variant = input.get("teams")
	if not teams is Dictionary:
		errors.append("input: teams missing")
		return errors
	for side: String in SIDES:
		var team: Variant = teams.get(side)
		if not team is Array:
			errors.append("input: team %s missing" % side)
			continue
		var size: int = team.size()
		if side == "player" and bridge > 0:
			if size > bridge:
				errors.append("input: a bridge takes %d units, has %d" % [bridge, size])
		elif side == "player" and size != PLAYER_TEAM_SIZE:
			errors.append("input: player team must have %d units, has %d" % [PLAYER_TEAM_SIZE, size])
		if size < 1 or size > ROWS * COLS - 1:
			errors.append("input: team %s must have 1 to %d units" % [side, ROWS * COLS - 1])
		var used := {}
		for i in size:
			var where := "input: %s[%d]" % [side, i]
			_validate_unit(errors, where, team[i], used)
			if team[i] is Dictionary:
				_validate_upgrades(errors, where, team[i], int(version) if known else 0)
				if team[i].has("health") and (side != "player" or not known
						or int(version) < VIGIL_VERSION or not _is_integer_in(team[i]["health"], 1, 1000)):
					errors.append("%s: health is 1 to 1000, a player unit of version %d" % [where, VIGIL_VERSION])
	return errors


func validate_log(combat_log: Dictionary, input: Dictionary, time_limit: float) -> PackedStringArray:
	var errors: PackedStringArray = []
	if combat_log.get("version") != VERSION:
		errors.append("log: version must be %d" % VERSION)
	var events: Variant = combat_log.get("events")
	if not events is Array or events.is_empty():
		errors.append("log: events missing or empty")
		return errors

	var expected_spawns := _expected_spawns(input)
	var units := {}  # uid -> {cell, hp, max_hp, shield, energy, max_energy, statuses, alive}
	var last_t := 0.0
	var ended := false
	for i in events.size():
		var where := "log: event %d" % i
		var event: Dictionary = events[i]
		if ended:
			errors.append("%s: event after end" % where)
			break
		if not _check_shape(errors, where, event):
			continue
		var t: float = event["t"]
		if t < last_t:
			errors.append("%s: t %.2f goes back in time (previous %.2f)" % [where, t, last_t])
		if t < 0.0 or t > time_limit:
			errors.append("%s: t %.2f outside [0, %.1f]" % [where, t, time_limit])
		last_t = t
		var type: String = event["type"]

		if type == "spawn":
			_apply_spawn(errors, where, event, units, expected_spawns)
			continue
		if units.size() < expected_spawns.size():
			errors.append("%s: %s before every unit has spawned" % [where, type])
		if type == "wind":
			_apply_wind(event, units)
		var refs_ok := true
		for ref: Variant in _refs(event):
			refs_ok = _check_ref(errors, where, ref, units) and refs_ok
		if not refs_ok:
			continue
		if not (type == "status" and event.get("op") == "remove"):
			_check_expiries(errors, where, units, t)
		if type == "end":
			ended = true
			_check_end(errors, where, event, units, input)
			continue
		if type == "phase":
			_check_phase(errors, where, event, units, input)
			continue
		if not type in ["wind", "hide", "reveal"]:
			_apply_effect(errors, where, event, units)

	if not ended:
		errors.append("log: no end event")
	for uid: String in units:
		if units[uid]["hp"] == 0 and units[uid]["alive"]:
			errors.append("log: %s reached 0 HP without a death event" % uid)
	return errors


func _validate_unit(errors: PackedStringArray, where: String, unit: Variant, used: Dictionary) -> void:
	if not unit is Dictionary:
		errors.append("%s: not an object" % where)
		return
	if not unit.get("monster_id") is String or (unit["monster_id"] as String).is_empty():
		errors.append("%s: monster_id missing" % where)
	if unit.has("source") and not unit["source"] in SOURCES:
		errors.append("%s: unknown source %s" % [where, str(unit["source"])])
	if not _is_integer(unit.get("level")) or int(unit["level"]) < 1:
		errors.append("%s: level must be an integer >= 1" % where)
	var row: Variant = unit.get("row")
	var col: Variant = unit.get("col")
	if not _is_integer(row) or not _is_integer(col) \
			or int(row) < 0 or int(row) >= ROWS or int(col) < 0 or int(col) >= COLS:
		errors.append("%s: cell out of the 2x3 grid" % where)
	else:
		var key := "%d,%d" % [int(row), int(col)]
		if used.has(key):
			errors.append("%s: cell %s already taken" % [where, key])
		used[key] = true
	var orders: Variant = unit.get("orders", {})
	if not orders is Dictionary:
		errors.append("%s: orders must be an object" % where)
		return
	if orders.has("target") and not orders["target"] in TARGET_ORDERS:
		errors.append("%s: unknown target order %s" % [where, str(orders["target"])])
	if orders.has("ultimate") and not orders["ultimate"] in ULTIMATE_ORDERS:
		errors.append("%s: unknown ultimate order %s" % [where, str(orders["ultimate"])])


## `stars`, `relics` and `talents` (contract C3 formats): from their version on, player monsters only.
## Whether a talent id fits the monster is checked by CombatEngine, which knows its role.
func _validate_upgrades(errors: PackedStringArray, where: String, unit: Dictionary, version: int) -> void:
	for key: String in KEY_VERSIONS:
		if not unit.has(key):
			continue
		if version < KEY_VERSIONS[key]:
			errors.append("%s: %s needs input version %d" % [where, key, KEY_VERSIONS[key]])
		elif unit.get("source", "monsters") != "monsters":
			errors.append("%s: %s is only allowed on a monsters unit" % [where, key])
	if unit.has("talents") and not _is_talent_list(unit["talents"]):
		errors.append("%s: talents must be %d ids or null" % [where, PlayerState.TALENT_TIERS])
	if unit.has("stars") and not _is_integer_in(unit["stars"], 0, PlayerState.STARS_MAX):
		errors.append("%s: stars must be an integer from 0 to %d" % [where, PlayerState.STARS_MAX])
	if not unit.has("relics"):
		return
	var relics: Variant = unit["relics"]
	if not relics is Array or relics.size() != PlayerState.RELIC_SLOTS:
		errors.append("%s: relics must have %d slots" % [where, PlayerState.RELIC_SLOTS])
		return
	var uniques := 0
	for relic: Variant in relics:
		if relic is Dictionary and relic.has("unique"):
			uniques += 1
			if version < UNIQUE_VERSION or relic.size() != 1 or not relic["unique"] is String \
					or relic["unique"] == "" or uniques > 1:
				errors.append("%s: invalid unique relic %s" % [where, str(relic)])
		elif relic != null and not (relic is Dictionary and relic.get("stat") in Upgrades.RELIC_STATS
				and _is_integer_in(relic.get("plus"), 0, PlayerState.RELIC_PLUS_MAX)):
			errors.append("%s: invalid relic %s" % [where, str(relic)])


func _validate_storyteller(errors: PackedStringArray, value: Variant) -> void:
	if not value is Dictionary or not value.keys().all(
			func(side: Variant) -> bool: return side in SIDES):
		errors.append("input: storyteller holds one bonus per side")
		return
	for side: String in value:
		var bonus: Variant = value[side]
		if not bonus is Dictionary or not bonus.keys().all(
				func(key: Variant) -> bool: return key in ["main", "unique", "milestones"]) \
				or not bonus.get("main", {}) is Dictionary or not bonus.get("unique", []) is Array:
			errors.append("input: invalid storyteller bonus of %s" % side)
			continue
		var main: Dictionary = bonus.get("main", {})
		for stat: Variant in main:
			if not stat in STORYTELLER_STATS or not _is_integer_in(main[stat], 0, 1000):
				errors.append("input: invalid storyteller stat %s" % str(stat))
		for unique: Variant in bonus.get("unique", []):
			if not unique is Dictionary or not unique.get("effect") in STORYTELLER_EFFECTS \
					or not _is_integer_in(unique.get("value"), 0,
							100 if unique.get("effect") == "start_energy" else 1000):
				errors.append("input: invalid storyteller effect %s" % str(unique))


## uid -> {side, row, col, monster_id, level}, in input order.
func _validate_vigil(errors: PackedStringArray, value: Variant) -> void:
	if not value is Array:
		errors.append("input: vigil is a list of powers")
		return
	for power: Variant in value:
		if not power is Dictionary or not power.get("effect") in VIGIL_EFFECTS \
				or not _is_integer_in(power.get("value"), 1, 1000):
			errors.append("input: invalid vigil power %s" % str(power))


func _expected_spawns(input: Dictionary) -> Dictionary:
	var spawns := {}
	var teams: Dictionary = input.get("teams", {})
	for side: String in SIDES:
		var team: Array = teams.get(side, [])
		for i in team.size():
			var unit: Dictionary = team[i]
			spawns["%s%d" % [UID_PREFIX[side], i]] = {
				"side": side, "row": int(unit.get("row", -1)), "col": int(unit.get("col", -1)),
				"monster_id": unit.get("monster_id"), "level": int(unit.get("level", 0)),
				"health": int(unit.get("health", 1000)),
			}
	return spawns


func _check_shape(errors: PackedStringArray, where: String, event: Variant) -> bool:
	if not event is Dictionary:
		errors.append("%s: not an object" % where)
		return false
	for key: String in ["t", "type", "actor", "targets"]:
		if not event.has(key):
			errors.append("%s: key %s missing" % [where, key])
			return false
	if not event["type"] in EVENT_TYPES:
		errors.append("%s: unknown type %s" % [where, str(event["type"])])
		return false
	if not (event["t"] is float or event["t"] is int) or not event["targets"] is Array:
		errors.append("%s: t must be a number and targets an array" % where)
		return false
	for key: String in REQUIRED_KEYS[event["type"]]:
		if not event.has(key):
			errors.append("%s (%s): key %s missing" % [where, event["type"], key])
			return false
	if event["actor"] != null and not event["actor"] is Dictionary:
		errors.append("%s: actor must be a unit reference or null" % where)
		return false
	var has_actor: bool = event["actor"] != null
	var target_count: int = event["targets"].size()
	match event["type"]:
		"end":
			if has_actor or target_count != 0:
				errors.append("%s: end has no actor and no targets" % where)
				return false
		"spawn", "death", "phase":
			if not has_actor or target_count != 0:
				errors.append("%s: %s needs an actor and no targets" % [where, event["type"]])
				return false
		"wind":
			if has_actor or target_count == 0:
				errors.append("%s: wind moves units, without an actor" % where)
				return false
		"action", "ultimate", "duo":
			if not has_actor or target_count == 0:
				errors.append("%s: %s needs an actor and targets" % [where, event["type"]])
				return false
		_:
			if target_count != 1:
				errors.append("%s: %s needs exactly one target" % [where, event["type"]])
				return false
	return true


## The units a wind moves swap rows: their new cell is the one of the event.
func _apply_wind(event: Dictionary, units: Dictionary) -> void:
	for ref: Variant in event["targets"]:
		if ref is Dictionary and units.has(ref.get("uid")):
			var cell: Dictionary = units[ref["uid"]]["cell"]
			cell["row"] = 1 - cell["row"]


func _refs(event: Dictionary) -> Array:
	var refs: Array = event["targets"].duplicate()
	if event["actor"] != null:
		refs.push_front(event["actor"])
	return refs


func _check_ref(errors: PackedStringArray, where: String, ref: Variant, units: Dictionary) -> bool:
	if not ref is Dictionary or not units.has(ref.get("uid")):
		errors.append("%s: unknown unit %s" % [where, str(ref)])
		return false
	var cell: Dictionary = units[ref["uid"]]["cell"]
	if ref.get("side") != cell["side"] or int(ref.get("row", -1)) != cell["row"] \
			or int(ref.get("col", -1)) != cell["col"]:
		errors.append("%s: cell of %s does not match its spawn" % [where, ref["uid"]])
		return false
	return true


func _apply_spawn(errors: PackedStringArray, where: String, event: Dictionary,
		units: Dictionary, expected: Dictionary) -> void:
	var actor: Dictionary = event["actor"]
	var uid: String = actor.get("uid", "")
	if event["t"] != 0.0:
		errors.append("%s: spawn of %s must be at t = 0" % [where, uid])
	if units.has(uid) or not expected.has(uid):
		errors.append("%s: unexpected or duplicate spawn %s" % [where, uid])
		return
	var spec: Dictionary = expected[uid]
	if actor.get("side") != spec["side"] or int(actor.get("row", -1)) != spec["row"] \
			or int(actor.get("col", -1)) != spec["col"]:
		errors.append("%s: spawn cell of %s differs from the input" % [where, uid])
	if event["monster_id"] != spec["monster_id"] or int(event["level"]) != spec["level"]:
		errors.append("%s: spawn of %s differs from the input" % [where, uid])
	if int(event["hp"]) != maxi(1, int(event["max_hp"]) * spec["health"] / 1000):
		errors.append("%s: %s must spawn at full HP, or at its input health" % [where, uid])
	if int(event["max_energy"]) <= 0 or int(event["energy"]) < 0 or int(event["energy"]) > int(event["max_energy"]):
		errors.append("%s: %s must spawn with 0 <= energy <= max_energy" % [where, uid])
	units[uid] = {
		"cell": {"side": spec["side"], "row": spec["row"], "col": spec["col"]},
		"hp": int(event["hp"]), "max_hp": int(event["max_hp"]),
		"shield": int(event["shield"]), "energy": int(event["energy"]),
		"max_energy": int(event["max_energy"]), "statuses": {}, "alive": true,
	}


## A boss enters its next phase: version 4 only, a living enemy, 2 then 3.
func _check_phase(errors: PackedStringArray, where: String, event: Dictionary, units: Dictionary,
		input: Dictionary) -> void:
	var unit: Dictionary = units[event["actor"]["uid"]]
	var number: Variant = event["phase"]
	var next: int = unit.get("phase", 1) + 1
	if int(input.get("version", 0)) < BOSS_RULES_VERSION or event["actor"]["side"] != "enemy" \
			or not unit["alive"] or not _is_integer(number) or int(number) != next or next > PHASE_MAX:
		errors.append("%s: unexpected phase %s" % [where, str(number)])
		return
	unit["phase"] = next


func _apply_effect(errors: PackedStringArray, where: String, event: Dictionary, units: Dictionary) -> void:
	var type: String = event["type"]
	if type == "death":
		var dead: Dictionary = units[event["actor"]["uid"]]
		if dead["hp"] != 0 or not dead["alive"]:
			errors.append("%s: death of a unit that is not at 0 HP" % where)
		dead["alive"] = false
		dead["statuses"].clear()  # statuses end silently on KO
		return
	if event["actor"] != null and not units[event["actor"]["uid"]]["alive"] and type in ["action", "ultimate"]:
		errors.append("%s: a KO unit acts" % where)
	if type in ["action", "ultimate"]:
		return
	var target: Dictionary = units[event["targets"][0]["uid"]]
	if not target["alive"]:
		errors.append("%s: %s on a KO unit" % [where, type])
	if event.has("cause") and not event["cause"] in CAUSES:
		errors.append("%s: unknown cause %s" % [where, str(event["cause"])])
	match type:
		"damage":
			if not event["effectiveness"] in EFFECTIVENESS:
				errors.append("%s: unknown effectiveness" % where)
			var absorbed := int(event["absorbed"])
			var hp := maxi(0, target["hp"] - (int(event["amount"]) - absorbed))
			_expect(errors, where, "shield", target["shield"] - absorbed, event["shield"])
			_expect(errors, where, "hp", hp, event["hp"])
			target["hp"] = hp
			target["shield"] = target["shield"] - absorbed
		"heal":
			var hp := mini(target["max_hp"], target["hp"] + int(event["amount"]))
			_expect(errors, where, "hp", hp, event["hp"])
			target["hp"] = hp
		"shield":
			_expect(errors, where, "shield", target["shield"] + int(event["amount"]), event["shield"])
			target["shield"] = int(event["shield"])
		"status":
			if not event["status"] in STATUSES or not event["op"] in STATUS_OPS:
				errors.append("%s: unknown status or op" % where)
				return
			_apply_status(errors, where, event, target)
		"energy":
			if not event["reason"] in ENERGY_REASONS:
				errors.append("%s: unknown energy reason %s" % [where, str(event["reason"])])
			var energy := clampi(target["energy"] + int(event["delta"]), 0, target["max_energy"])
			_expect(errors, where, "energy", energy, event["energy"])
			target["energy"] = energy


func _check_end(errors: PackedStringArray, where: String, event: Dictionary,
		units: Dictionary, input: Dictionary) -> void:
	if not event["winner"] in WINNERS or not event["reason"] in END_REASONS:
		errors.append("%s: unknown winner or reason" % where)
		return
	if absf(float(event["duration"]) - float(event["t"])) > 0.0001:
		errors.append("%s: duration must equal t" % where)
	var boss_mode: bool = input.get("mode") == "boss"
	if boss_mode != event.has("score"):
		errors.append("%s: score is present in boss mode only" % where)
	var alive := {"player": 0, "enemy": 0}
	for uid: String in units:
		if units[uid]["alive"]:
			alive[units[uid]["cell"]["side"]] += 1
	match event["reason"]:
		"all_ko":
			var loser: String = "enemy" if event["winner"] == "player" else "player"
			if event["winner"] == "none" or alive[loser] != 0 or alive[event["winner"]] == 0:
				errors.append("%s: all_ko does not match the units still alive" % where)
		"time_limit":
			if boss_mode or event["winner"] != "enemy":
				errors.append("%s: time_limit is a tower-mode defeat" % where)
		"scoring_end":
			if not boss_mode or event["winner"] != "none":
				errors.append("%s: scoring_end is a boss-mode end with no winner" % where)


func _expect(errors: PackedStringArray, where: String, key: String, expected: int, actual: Variant) -> void:
	if int(actual) != expected:
		errors.append("%s: %s is %s, replay gives %d" % [where, key, str(actual), expected])


func _is_integer(value: Variant) -> bool:
	return value is int or (value is float and is_equal_approx(value, roundf(value)))


func _is_talent_list(value: Variant) -> bool:
	return value is Array and value.size() == PlayerState.TALENT_TIERS \
			and value.all(func(id: Variant) -> bool: return id == null or id is String)


func _is_integer_in(value: Variant, low: int, high: int) -> bool:
	return _is_integer(value) and int(value) >= low and int(value) <= high


func _apply_status(errors: PackedStringArray, where: String, event: Dictionary, target: Dictionary) -> void:
	var status: Variant = event["status"]
	var t: float = event["t"]
	if event["op"] == "apply":
		if not (event.get("duration") is float or event.get("duration") is int) or event["duration"] <= 0:
			errors.append("%s: status apply needs a positive duration" % where)
			return
		target["statuses"][status] = t + float(event["duration"])
		return
	if not target["statuses"].has(status):
		errors.append("%s: remove of %s that is not active" % [where, str(status)])
		return
	if t > target["statuses"][status] + TIME_EPSILON:
		errors.append("%s: %s removed after its expiry" % [where, str(status)])
	target["statuses"].erase(status)


## A status due to expire at or before `t` must have its `remove` before any other event at `t`.
func _check_expiries(errors: PackedStringArray, where: String, units: Dictionary, t: float) -> void:
	for uid: String in units:
		var statuses: Dictionary = units[uid]["statuses"]
		for status: Variant in statuses.keys():
			if statuses[status] <= t + TIME_EPSILON:
				errors.append("%s: %s on %s expired at %.2f without a remove" % [where, str(status), uid, statuses[status]])
				statuses.erase(status)
