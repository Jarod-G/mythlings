class_name CombatEngine
extends RefCounted
## The deterministic combat loop (E1-3, GDD §5): takes a contract C1 combat input and returns the
## C1 combat log. Same input → same log, event by event.
##
## - Time runs in fixed ticks (`combat_tick`). Every tick each living unit adds its SPD to its
##   action gauge; a unit acts when the gauge holds `action_gauge_size` points per simulated second
##   of SPD (kept as integers, so exact ties are exact). Several units ready in the same tick act in
##   order of gauge, then SPD; the seeded `Rng` only ranks units that are tied on both.
## - A basic attack gives `energy_per_basic_attack` to the attacker and `energy_per_hit_taken` to
##   the unit hit. A unit whose energy reaches `energy_max` casts its ultimate at once, before the
##   next action.
## - The fight stops at `combat_time_limit`: a defeat in tower mode, the end of scoring in boss mode.
##
## Pre-combat orders (CombatOrders) choose the target, and can hold a full ultimate until its
## trigger is true; a unit holding one keeps attacking.
##
## Out of scope here: skill effects (E1-6). Until E1-6, an ultimate
## aimed at enemies deals one basic hit to every unit of its area (C2 shape), and an ultimate aimed
## at allies has no effect yet. A level scales HP, ATK and DEF
## (`stat_growth_per_level`), never SPD.

const BALANCE_IDS := {
	"tick": "combat_tick",
	"time_limit": "combat_time_limit",
	"gauge_size": "action_gauge_size",
	"energy_basic": "energy_per_basic_attack",
	"energy_hit": "energy_per_hit_taken",
	"defense_constant": "damage_defense_constant",
	"damage_min": "damage_min",
	"stat_growth": "stat_growth_per_level",
	"boss_threshold": "ultimate_boss_hp_threshold",
	"ally_threshold": "ultimate_ally_hp_threshold",
}
const OFFENSIVE_SIDE := "enemy"
const TIME_DECIMALS := 0.0001

## Problems of the last `simulate` call (invalid input, unknown monster id…).
var errors: PackedStringArray = []

## Balance values (balance.csv), see BALANCE_IDS.
var tick := 0.0
var time_limit := 0.0
var gauge_size := 0.0
var energy_basic := 0
var energy_hit := 0
var defense_constant := 0.0
var damage_min := 0
var stat_growth := 0.0
var boss_threshold := 0.0
var ally_threshold := 0.0

var _loader: DataLoader
var _catalog: MonsterCatalog
var _skills: Dictionary
var _enemies: Dictionary
var _types: TypeChart

# State of the fight being simulated.
var _units: Array[CombatUnit] = []
var _events: Array = []
var _t := 0.0
var _mode := ""
var _score := 0


## `tables` holds the DataLoader tables "monsters", "skills", "enemies" and "balance".
## Missing balance values go to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	_loader = loader
	var balance: Dictionary = tables.get("balance", {})
	_skills = tables.get("skills", {})
	_enemies = tables.get("enemies", {})
	_catalog = MonsterCatalog.new(loader, tables.get("monsters", {}), _skills, balance)
	_types = TypeChart.new(loader, balance)
	for key: String in BALANCE_IDS:
		var id: String = BALANCE_IDS[key]
		if not balance.has(id):
			loader.errors.append("balance: missing value \"%s\"" % id)
			continue
		var value: float = balance[id]["value"]
		if get(key) is int:
			set(key, int(value))
		else:
			set(key, value)


## Loads every table the engine needs from `data_dir`.
static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> CombatEngine:
	var tables := {}
	for table: String in ["monsters", "skills", "enemies", "balance"]:
		tables[table] = loader.load_table(table, data_dir)
	return CombatEngine.new(loader, tables)


## Simulates the fight of a C1 `input`. Returns the C1 log, or `{}` when the input is invalid
## (see `errors`).
func simulate(input: Dictionary) -> Dictionary:
	errors = CombatLogValidator.new().validate_input(input)
	if tick <= 0.0 or time_limit <= 0.0 or gauge_size <= 0.0:
		errors.append("balance: combat_tick, combat_time_limit and action_gauge_size must be > 0")
	if not errors.is_empty():
		return {}
	_units = _build_units(input)
	if not errors.is_empty():
		return {}
	_events = []
	_t = 0.0
	_mode = input["mode"]
	_score = 0
	_rank_ties(Rng.new(int(input["seed"])))
	for unit in _units:
		_spawn(unit)
	_run()
	return {"version": CombatLogValidator.VERSION, "events": _events}


func _run() -> void:
	var threshold := roundi(gauge_size / tick)
	var steps := roundi(time_limit / tick)
	for step in range(1, steps):
		_t = snappedf(step * tick, TIME_DECIMALS)
		if _cast_ready_ultimates():
			return
		var ready: Array[CombatUnit] = []
		for unit in _living(""):
			unit.gauge += unit.definition.spd
			if unit.gauge >= threshold:
				ready.append(unit)
		ready.sort_custom(_acts_before)
		for unit in ready:
			if not unit.is_alive():
				continue
			unit.gauge -= threshold
			_basic_attack(unit)
			if _ended_by_ko() or _cast_ready_ultimates():
				return
	_t = snappedf(time_limit, TIME_DECIMALS)
	if _mode == "boss":
		_end("none", "scoring_end")
	else:
		_end("enemy", "time_limit")


# --- actions -------------------------------------------------------------------------

func _basic_attack(attacker: CombatUnit) -> void:
	var target := _basic_target(attacker)
	_emit("action", attacker, [target])
	var killed := _hit(attacker, target, "basic")
	_gain_energy(attacker, attacker, energy_basic, "basic_attack")
	if not killed:
		_gain_energy(attacker, target, energy_hit, "hit_taken")
	else:
		_death(target, attacker)


## Casts every full-energy ultimate, fastest first, until none is ready. True when the fight ended.
func _cast_ready_ultimates() -> bool:
	while true:
		var ready: Array[CombatUnit] = []
		for unit in _living(""):
			if unit.definition.has_ultimate() and unit.is_energy_full() and _order_allows_ultimate(unit):
				ready.append(unit)
		if ready.is_empty():
			return false
		ready.sort_custom(_acts_before)
		_ultimate(ready[0])
		if _ended_by_ko():
			return true
	return false


func _ultimate(caster: CombatUnit) -> void:
	var skill: Dictionary = _skills.get(caster.definition.ultimate_id, {})
	var shape: String = skill.get("shape", "single")
	var offensive: bool = skill.get("side") == OFFENSIVE_SIDE
	var pool := _living(_other(caster.side)) if offensive else _living(caster.side)
	var center := _basic_target(caster).cell if offensive else caster.cell
	var hits: Array[CombatUnit] = []
	for cell in Grid.units_hit(shape, center, caster.cell, _cells(pool)):
		hits.append(_at(pool, cell))
	if hits.is_empty():
		hits.append(_at(pool, center))
	_emit("ultimate", caster, hits, {"skill_id": caster.definition.ultimate_id})
	var killed: Array[CombatUnit] = []
	if offensive:
		for target in hits:
			if _hit(caster, target, "ultimate"):
				killed.append(target)
	_gain_energy(caster, caster, -caster.max_energy, "ultimate_cast")
	if offensive:
		for target in hits:
			if target.is_alive():
				_gain_energy(caster, target, energy_hit, "hit_taken")
	for target in killed:
		_death(target, caster)


## The target order of the attacker, within the targeting rules (CombatOrders, Grid).
func _basic_target(attacker: CombatUnit) -> CombatUnit:
	return CombatOrders.pick_target(attacker, _living(_other(attacker.side)))


func _order_allows_ultimate(caster: CombatUnit) -> bool:
	return CombatOrders.allows_ultimate(caster, _side(caster.side), _side(_other(caster.side)),
			boss_threshold, ally_threshold)


## Deals one hit: ATK × K / (K + DEF) × type chart, at least `damage_min`; the shield absorbs
## first. Returns true when the target is KO.
func _hit(attacker: CombatUnit, target: CombatUnit, cause: String) -> bool:
	var attack := attacker.definition
	var defence := target.definition
	var raw := attack.atk * defense_constant / (defense_constant + defence.def)
	var amount := maxi(damage_min, roundi(raw * _types.multiplier(attack.element, defence.element)))
	var absorbed := mini(target.shield, amount)
	var hp_before := target.hp
	target.shield -= absorbed
	target.take_damage(amount - absorbed)
	if target.side == "enemy":
		_score += absorbed + hp_before - target.hp
	_emit("damage", attacker, [target], {
		"cause": cause, "amount": amount, "absorbed": absorbed, "hp": target.hp,
		"shield": target.shield, "effectiveness": _types.relation(attack.element, defence.element),
	})
	return not target.is_alive()


func _gain_energy(source: CombatUnit, target: CombatUnit, delta: int, reason: String) -> void:
	var before := target.energy
	target.add_energy(delta)
	if target.energy != before:
		_emit("energy", source, [target], {"reason": reason, "delta": target.energy - before, "energy": target.energy})


func _death(unit: CombatUnit, by: CombatUnit) -> void:
	_emit("death", unit, [], {"by": by.uid})


func _ended_by_ko() -> bool:
	if _living("enemy").is_empty():
		_end("player", "all_ko")
		return true
	if _living("player").is_empty():
		_end("enemy", "all_ko")
		return true
	return false


func _end(winner: String, reason: String) -> void:
	var extra := {"winner": winner, "reason": reason, "duration": _t}
	if _mode == "boss":
		extra["score"] = _score
	_emit("end", null, [], extra)


# --- setup ---------------------------------------------------------------------------

func _build_units(input: Dictionary) -> Array[CombatUnit]:
	var units: Array[CombatUnit] = []
	for side: String in CombatLogValidator.SIDES:
		var team: Array = input["teams"][side]
		for i in team.size():
			var spec: Dictionary = team[i]
			var definition := _definition(spec.get("source", "monsters"), spec["monster_id"])
			if definition == null:
				continue
			var level := int(spec["level"])
			var unit := CombatUnit.new(definition.at_level(level, stat_growth), _catalog.energy_max)
			unit.uid = "%s%d" % [CombatLogValidator.UID_PREFIX[side], i]
			unit.side = side
			unit.cell = Vector2i(int(spec["col"]), int(spec["row"]))
			unit.level = level
			var orders: Dictionary = spec.get("orders", {})
			unit.target_order = orders.get("target", CombatOrders.CLOSEST)
			unit.ultimate_order = orders.get("ultimate", CombatOrders.ASAP)
			units.append(unit)
	return units


func _definition(source: String, id: String) -> MonsterDef:
	if source == "enemies":
		if _enemies.has(id):
			return MonsterDef.from_enemy(_enemies[id])
	elif _catalog.has(id):
		return _catalog.get_def(id)
	errors.append("input: unknown %s id \"%s\"" % [source, id])
	return null


## Gives every unit a seeded rank, used only when two units tie on gauge and SPD.
func _rank_ties(rng: Rng) -> void:
	var order := _units.duplicate()
	rng.shuffle(order)
	for i in order.size():
		(order[i] as CombatUnit).tie_rank = i


func _spawn(unit: CombatUnit) -> void:
	_emit("spawn", unit, [], {
		"monster_id": unit.definition.id, "level": unit.level, "hp": unit.hp, "max_hp": unit.max_hp,
		"energy": unit.energy, "max_energy": unit.max_energy, "shield": unit.shield,
	})


# --- helpers -------------------------------------------------------------------------

func _emit(type: String, actor: CombatUnit, targets: Array[CombatUnit], extra := {}) -> void:
	var refs := []
	for target in targets:
		refs.append(target.ref())
	var event := {"t": _t, "type": type, "actor": null, "targets": refs}
	if actor:
		event["actor"] = actor.ref()
	event.merge(extra)
	_events.append(event)


## Living units of `side`, or of both sides when `side` is empty, in uid order.
func _living(side: String) -> Array[CombatUnit]:
	var result: Array[CombatUnit] = []
	for unit in _units:
		if unit.is_alive() and (side == "" or unit.side == side):
			result.append(unit)
	return result


## Every unit of `side`, KO included.
func _side(side: String) -> Array[CombatUnit]:
	var result: Array[CombatUnit] = []
	for unit in _units:
		if unit.side == side:
			result.append(unit)
	return result


static func _cells(units: Array[CombatUnit]) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for unit in units:
		cells.append(unit.cell)
	return cells


static func _at(units: Array[CombatUnit], cell: Vector2i) -> CombatUnit:
	for unit in units:
		if unit.cell == cell:
			return unit
	return null


static func _other(side: String) -> String:
	return "enemy" if side == "player" else "player"


## Fuller gauge first, then higher SPD, then the seeded rank.
static func _acts_before(a: CombatUnit, b: CombatUnit) -> bool:
	if a.gauge != b.gauge:
		return a.gauge > b.gauge
	if a.definition.spd != b.definition.spd:
		return a.definition.spd > b.definition.spd
	return a.tie_rank < b.tie_rank
