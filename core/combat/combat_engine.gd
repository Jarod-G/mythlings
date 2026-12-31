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
##   every unit damaged. A unit whose energy reaches `energy_max` casts its ultimate at once, before
##   the next action.
## - Skills do what their `skill_effects.csv` rows say (SkillEffects): passives at the start of the
##   fight or with each basic attack, ultimates when cast. A stunned unit neither fills its gauge nor
##   casts. A taunting unit draws the basic attacks and aimed ultimates of the enemies that can reach
##   it. Statuses last a whole number of ticks and are removed before anything else at that time.
## - The fight stops at `combat_time_limit`: a defeat in tower mode, the end of scoring in boss mode.
##
## Pre-combat orders (CombatOrders) choose the target, and can hold a full ultimate until its
## trigger is true; a unit holding one keeps attacking. A reachable taunting enemy beats the target
## order.
##
## Lineage synergies (Lineages) are counted per side when the fight starts and go to the members of
## the lineage; their start shields and energy come before the start passives.
##
## A level scales HP, ATK and DEF (`stat_growth_per_level`), never SPD.
##
## The Storyteller gear (C1 version 6) raises the stats of its side at spawn and gives team-wide
## effects. Their rolls use the fight's `Rng`, only when the value is above 0.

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
## The DataLoader tables of a full engine.
const TABLES: Array[String] = ["monsters", "skills", "skill_effects", "enemies", "lineages",
		"balance", "awakening", "relic_stats", "talents", "talent_tiers", "hidden_links", "duo_effects", "titans",
		"boss_phases", "affixes", "unique_relics"]
const OFFENSIVE_SIDE := "enemy"
const BLAST: Array[String] = ["flame", "storm"]
const TIME_DECIMALS := 0.0001
## Roles whose basic attack is a melee hit (GDD Â§8), the ones a counter-attack answers.
const MELEE_ROLES: Array[String] = ["guardian", "blade", "stalker"]


## What one action did, resolved after its effect events: energy changes, then deaths (C1 §3.2).
class Outcome:
	var damaged: Array[CombatUnit] = []
	var drains: Array = []  # [target, energy points]
	var killed: Array[CombatUnit] = []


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
## Trial (Jarod, 30/12): with `by_hand`, the player's units keep a full gauge until `casts`
## (uid -> times of the taps, in seconds) lets them go. Ultimates of the player that follow each
## other within `combo_window` seconds make a chain: `combo_bonus` of their power per link, so a
## lone one is weaker than usual. Off, nothing changes.
var by_hand := false
var casts := {}
var combo_window := 0.0
var combo_bonus := 0.0
var combo_max := 0
## A fire ultimate, then a storm one: the blast adds this on top.
var blast_bonus := 0.0

var _loader: DataLoader
var _catalog: MonsterCatalog
var _effects: SkillEffects
var _enemies: Dictionary
var _types: TypeChart
var _lineages: Lineages
var _links: HiddenLinks
var _duo_effects: SkillEffects
# Duos (C1 version 7): the active links not yet due, those waiting to fire, and who has cast.
var _duos: Array[Dictionary] = []  # {link_id, order, a, b}
var _due_duos: Array[Dictionary] = []
var _cast_uids := {}
var _boss_rules: BossRules
var _player_mods := {}  # affix effect on the player team -> value
var _upgrades: Upgrades  # null without the upgrade tables
var _talents: Talents  # null without the talent tables
var _uniques: UniqueRelics  # null without the unique relic table

# State of the fight being simulated.
var _units: Array[CombatUnit] = []
var _events: Array = []
var _step := 0
var _t := 0.0
var _mode := ""
var _score := 0
var _pack_targets := {}  # side -> the enemy its shared-target members attack
var _rng: Rng
var _gear := {}  # side -> {"main": {stat: per mille}, "effects": {id: value}, "element": ""}
var _crit_multiplier := 1.0
var _gear_regen_seconds := 0.0
var _rule := ""  # the level rule of the fight (C1 version 9), "" without one
var _rule_ticks := 0  # wind: ticks between two swaps; hidden: tick the enemy shows at
var _vigil := {}  # effect -> value: the powers of a Veillée run (C1 version 8), player side
var _spared := {}  # uid -> the cheat_death power already saved it
var _casts_done := {}  # uid -> taps already used
var _held := {}  # uid -> energy gained while its gauge was full
var _chain := 0
var _chain_step := 0
var _chain_uids := {}  # each monster counts once in a chain
var _chain_element := ""
var _chain_power := 1.0


## `tables` holds the DataLoader tables "monsters", "skills", "skill_effects", "enemies", "lineages"
## and "balance", plus "awakening" and "relic_stats" to fight with upgraded monsters, and "talents"
## and "talent_tiers" to fight with talents. Missing balance values go to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	_loader = loader
	var balance: Dictionary = tables.get("balance", {})
	var skills: Dictionary = tables.get("skills", {})
	_enemies = tables.get("enemies", {})
	_catalog = MonsterCatalog.new(loader, tables.get("monsters", {}), skills, balance)
	_effects = SkillEffects.new(loader, tables.get("skill_effects", {}), skills)
	_types = TypeChart.new(loader, balance)
	_lineages = Lineages.new(loader, tables.get("lineages", {}))
	_links = HiddenLinks.new(loader, tables.get("hidden_links", {}), _catalog, balance)
	_duo_effects = _links.duo_effects(loader, tables.get("duo_effects", {}))
	_boss_rules = BossRules.new(loader, tables)
	_crit_multiplier = balance.get("crit_damage_multiplier", {}).get("value", 1.0)
	_gear_regen_seconds = balance.get("gear_regen_seconds", {}).get("value", 0.0)
	combo_window = balance.get("trial_combo_window", {}).get("value", 0.0)
	combo_bonus = balance.get("trial_combo_bonus", {}).get("value", 0.0)
	combo_max = int(balance.get("trial_combo_max", {}).get("value", 1))
	blast_bonus = balance.get("trial_blast_bonus", {}).get("value", 0.0)
	if tables.has("awakening") and tables.has("relic_stats"):
		_upgrades = Upgrades.new(loader, tables["awakening"], tables["relic_stats"], balance)
	if tables.has("talents") and tables.has("talent_tiers"):
		_talents = Talents.new(loader, tables["talents"], tables["talent_tiers"], balance)
	if tables.has("unique_relics"):
		_uniques = UniqueRelics.new(loader, tables["unique_relics"])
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


## Loads every table the engine needs (TABLES) from `data_dir`.
static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> CombatEngine:
	var tables := {}
	for table: String in TABLES:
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
	_setup_gear(input)
	_setup_vigil(input)
	_units = _build_units(input)
	if not errors.is_empty():
		return {}
	_events = []
	_casts_done = {}
	_held = {}
	_chain = 0
	_chain_uids = {}
	_chain_power = 1.0
	_step = 0
	_t = 0.0
	_mode = input["mode"]
	_score = 0
	_pack_targets = {}
	if not _setup_boss_rules(input):
		return {}
	_rng = Rng.new(int(input["seed"]))
	_rank_ties(_rng)
	_pick_main_elements()
	_assign_synergies()
	for unit in _units:
		_spawn(unit)
	_start_bonuses()
	_start_links(input)
	_start_affix_shields()
	_setup_duos(input)
	_setup_level_rule(input)
	_run()
	return {"version": CombatLogValidator.VERSION, "events": _events}


func _run() -> void:
	if _start_passives():
		return
	var threshold := roundi(gauge_size / tick)
	var steps := roundi(time_limit / tick)
	for unit in _units:
		unit.gauge = threshold * _gear_value(unit, "first_turn_speed") / 1000
	for step in range(1, steps):
		_advance_to(step, snappedf(step * tick, TIME_DECIMALS))
		_apply_level_rule(step)
		_recharge_shields(step, steps)
		_regenerate(step)
		_regenerate_gear(step)
		if _burn(step):
			return
		if _cast_ready_ultimates():
			return
		var ready: Array[CombatUnit] = []
		for unit in _living(""):
			if unit.has_status(SkillEffects.STUN):
				continue
			unit.gauge += roundi(unit.definition.spd
					* (1.0 + unit.boss_bonus.get(BossRules.BOSS_SPD, 0.0)))
			if unit.gauge >= threshold:
				ready.append(unit)
		ready.sort_custom(_acts_before)
		for unit in ready:
			if not unit.is_alive() or unit.has_status(SkillEffects.STUN):
				continue
			unit.gauge -= threshold
			_basic_attack(unit)
			if _ended_by_ko() or _cast_ready_ultimates():
				return
	_advance_to(steps, snappedf(time_limit, TIME_DECIMALS))
	if _mode == "boss":
		_end("none", "scoring_end")
	else:
		_end("enemy", "time_limit")


## Moves the clock and removes the statuses that expire now.
func _advance_to(step: int, t: float) -> void:
	_step = step
	_t = t
	for unit in _living(""):
		for status: String in unit.statuses.keys():
			if unit.statuses[status]["until"] <= step:
				var cause: String = unit.statuses[status]["cause"]
				unit.statuses.erase(status)
				_emit("status", null, [unit], {"cause": cause, "status": status, "op": "remove"})


# --- lineage synergies ---------------------------------------------------------------

func _assign_synergies() -> void:
	for unit in _units:
		var lineage := unit.definition.lineage
		var members := _side(unit.side).filter(
				func(other: CombatUnit) -> bool: return other.definition.lineage == lineage).size()
		unit.synergy = _lineages.bonuses(lineage, members)
		unit.cancels_hit = _bonus(unit, Lineages.CANCEL_FIRST_HIT) > 0.0
		unit.dodges_control = _bonus(unit, Lineages.DODGE_FIRST_CONTROL) > 0.0
		var discount := _bonus(unit, Lineages.FIRST_ULTIMATE_DISCOUNT)
		unit.ultimate_cost = roundi(unit.max_energy * (1.0 - discount))


## A unit bonus from its lineage synergy, its talents and its unique relic together.
func _bonus(unit: CombatUnit, effect: String) -> float:
	return unit.synergy.get(effect, 0.0) + unit.talent_effects.get(effect, 0.0) \
			+ unit.relic_effects.get(effect, 0.0)


## Start shields and energy, in uid order: all the lineage ones (cause `lineage`), then all the
## talent ones (cause `passive`), then all the unique relic ones (cause `relic`).
func _start_bonuses() -> void:
	for unit in _units:
		_start_shield(unit, _lineage_shield(unit), "lineage")
		_gain_energy(null, unit, int(unit.synergy.get(Lineages.START_ENERGY, 0)), "lineage")
	for unit in _units:
		var share: float = unit.talent_effects.get(Lineages.START_SHIELD, 0.0)
		_start_shield(unit, roundi(unit.max_hp * share), "passive")
		_gain_energy(null, unit, int(unit.talent_effects.get(Lineages.START_ENERGY, 0)), "passive")
	for unit in _units:
		var share: float = unit.relic_effects.get(Lineages.START_SHIELD, 0.0)
		_start_shield(unit, roundi(unit.max_hp * share), "relic")
		_gain_energy(null, unit, int(unit.relic_effects.get(Lineages.START_ENERGY, 0)), "relic")
	for unit in _units:
		_start_shield(unit, unit.max_hp * _gear_value(unit, "start_shield") / 1000, "gear")
		_gain_energy(null, unit, _gear_value(unit, "start_energy"), "gear")


## Hidden link shields (cause `link`), after the lineage and talent ones, side by side.
func _start_links(input: Dictionary) -> void:
	for side: String in CombatLogValidator.SIDES:
		for link: Dictionary in _links.active(input["teams"][side]):
			for index: int in link["units"]:
				var uid := "%s%d" % [CombatLogValidator.UID_PREFIX[side], index]
				for unit in _units:
					if unit.uid == uid:
						_start_shield(unit, roundi(unit.max_hp * link["shield"]), "link")


func _setup_duos(input: Dictionary) -> void:
	_duos = []
	_due_duos = []
	_cast_uids = {}
	if int(input["version"]) < CombatLogValidator.DUO_VERSION:
		return
	for side: String in CombatLogValidator.SIDES:
		for link: Dictionary in _links.active(input["teams"][side]):
			var pair: Array = []
			for index: int in link["units"]:
				var uid := "%s%d" % [CombatLogValidator.UID_PREFIX[side], index]
				pair.append(_units.filter(func(unit: CombatUnit) -> bool: return unit.uid == uid)[0])
			_duos.append({"link_id": link["id"], "a": pair[0], "b": pair[1],
					"order": _links.ids().find(link["id"]) * 2 + CombatLogValidator.SIDES.find(side)})


## The links both monsters of which have now cast: due if both are alive, else lost.
func _queue_duos() -> void:
	for duo: Dictionary in _duos.duplicate():
		var a: CombatUnit = duo["a"]
		var b: CombatUnit = duo["b"]
		if _cast_uids.has(a.uid) and _cast_uids.has(b.uid):
			_duos.erase(duo)
			if a.is_alive() and b.is_alive():
				_due_duos.append(duo)
	_due_duos.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["order"] < y["order"])


## `monster_a` leads: its ATK and place aim the effects. Its two monsters gain no energy for casting.
func _duo(duo: Dictionary) -> void:
	var leader: CombatUnit = duo["a"]
	if _living(_other(leader.side)).is_empty() or _living(leader.side).is_empty():
		return
	var focus := _basic_target(leader).cell
	var rows := _duo_effects.rows(duo["link_id"], "cast")
	var targets_by_row: Array = []
	var all: Array[CombatUnit] = []
	for row: Dictionary in rows:
		var targets := _effect_targets(leader, row, focus)
		targets_by_row.append(targets)
		for target in targets:
			if not target in all:
				all.append(target)
	if all.is_empty():
		all.append(leader)
	_emit("duo", leader, all, {"link_id": duo["link_id"], "partner": (duo["b"] as CombatUnit).ref()})
	var outcome := Outcome.new()
	for i in rows.size():
		_apply(leader, rows[i], targets_by_row[i], "duo", outcome)
	for target in outcome.damaged:
		if target.is_alive():
			_gain_energy(leader, target, energy_hit, "duo")
	for drain: Array in outcome.drains:
		if (drain[0] as CombatUnit).is_alive():
			_gain_energy(leader, drain[0], -drain[1], "duo")
	for target in outcome.killed:
		_death(target, leader)
	_check_phases()


## Refills the lineage shield of the units whose recharge time is this tick.
func _recharge_shields(step: int, steps: int) -> void:
	for unit in _living(""):
		if unit.synergy.has(Lineages.SHIELD_RECHARGE) \
				and step == roundi(steps * unit.synergy[Lineages.SHIELD_RECHARGE]):
			_start_shield(unit, _lineage_shield(unit) - unit.shield, "lineage")


func _lineage_shield(unit: CombatUnit) -> int:
	return roundi(unit.max_hp * unit.synergy.get(Lineages.START_SHIELD, 0.0))


## Adds a shield that has no source skill.
func _start_shield(unit: CombatUnit, amount: int, cause: String) -> void:
	if amount > 0:
		unit.shield += amount
		_emit("shield", null, [unit], {"cause": cause, "amount": amount, "shield": unit.shield})


## ATK, raised for each living member of the lineage when the synergy says so, up to its cap.
func _attack_of(unit: CombatUnit) -> int:
	var boost: float = unit.boss_bonus.get(BossRules.BOSS_ATK, 0.0)
	var atk := unit.definition.atk * (1.0 + boost)
	var per_member: float = unit.synergy.get(Lineages.ATTACK_PER_MEMBER, 0.0)
	if per_member == 0.0:
		return roundi(atk)
	var members := _living(unit.side).filter(func(other: CombatUnit) -> bool:
		return other.definition.lineage == unit.definition.lineage).size()
	var bonus := minf(per_member * members, unit.synergy.get(Lineages.ATTACK_CAP, INF))
	return roundi(atk * (1.0 + bonus))


## Share of the heals of `side` removed by the living members of the other side.
func _heal_cut(side: String) -> float:
	var cut := 0.0
	var cap := 1.0
	for unit in _living(_other(side)):
		if unit.synergy.has(Lineages.ENEMY_HEAL_CUT):
			cut += unit.synergy[Lineages.ENEMY_HEAL_CUT]
			cap = unit.synergy.get(Lineages.ENEMY_HEAL_CUT_CAP, cap)
	return minf(cut, cap)


## Heals `target`; what exceeds its max HP becomes shield when the source's synergy says so.
func _heal(source: CombatUnit, target: CombatUnit, power: int, cause: String) -> void:
	var withered: float = _player_mods.get(BossRules.PLAYER_HEAL_CUT, 0.0) \
			if target.side == "player" else 0.0
	var amount := roundi(power * (1.0 - _heal_cut(target.side)) * (1.0 - withered))
	amount = _per_mille(amount, _gear_value(target, "heal_bonus"))
	var before := target.hp
	target.heal(amount)
	var healed := target.hp - before
	if healed > 0:
		_emit("heal", source, [target], {"cause": cause, "amount": healed, "hp": target.hp})
	var overheal := roundi((amount - healed) * source.synergy.get(Lineages.OVERHEAL_SHIELD, 0.0))
	if overheal > 0:
		target.shield += overheal
		_emit("shield", source, [target], {"cause": "lineage", "amount": overheal, "shield": target.shield})


# --- actions -------------------------------------------------------------------------

## Start-of-fight passives, fastest owner first. True when the fight ended.
func _start_passives() -> bool:
	var owners := _living("")
	owners.sort_custom(_acts_before)
	for unit in owners:
		if not unit.is_alive():
			continue
		var outcome := Outcome.new()
		var focus := _basic_target(unit).cell
		for row: Dictionary in _effects.rows(unit.definition.passive_id, "start"):
			_apply(unit, row, _effect_targets(unit, row, focus), "passive", outcome)
		_resolve(unit, outcome, 0, "")
		if _ended_by_ko():
			return true
	return false


## `countered` is the unit a counter-attack strikes back at; a counter is never countered.
func _basic_attack(attacker: CombatUnit, countered: CombatUnit = null) -> void:
	var target := countered if countered != null else _basic_target(attacker)
	if attacker.synergy.has(Lineages.SHARED_TARGET) and countered == null:
		_pack_targets[attacker.side] = target
	_emit("action", attacker, [target], {} if countered == null else {"counter": true})
	var outcome := Outcome.new()
	_damage(attacker, target, 1.0, "basic", outcome)
	_splash(attacker, target, outcome)
	for row: Dictionary in _effects.rows(attacker.definition.passive_id, "attack"):
		_apply(attacker, row, _effect_targets(attacker, row, target.cell), "passive", outcome)
	var hit := target in outcome.damaged
	_resolve(attacker, outcome,
			_per_mille(energy_basic, _gear_value(attacker, "energy_per_hit")), "basic_attack")
	if countered == null and hit and attacker.definition.role in MELEE_ROLES \
			and attacker.is_alive() and target.is_alive() \
			and not target.has_status(SkillEffects.STUN) \
			and _rolls(_gear_value(target, "counter_chance")):
		_basic_attack(target, attacker)


## Casts every full-energy ultimate, fastest first, until none is ready. True when the fight ended.
func _cast_ready_ultimates() -> bool:
	while true:
		var ready: Array[CombatUnit] = []
		for unit in _living(""):
			if unit.definition.has_ultimate() and unit.energy >= unit.ultimate_cost \
					and not unit.has_status(SkillEffects.STUN) and _order_allows_ultimate(unit):
				ready.append(unit)
		if not ready.is_empty():
			ready.sort_custom(_acts_before)
			_ultimate(ready[0])
			_cast_uids[ready[0].uid] = true
			_queue_duos()
		elif not _due_duos.is_empty():
			_duo(_due_duos.pop_front())
		else:
			return false
		if _ended_by_ko():
			return true
	return false


## Targets are chosen before any effect applies; the `ultimate` event lists all of them.
func _ultimate(caster: CombatUnit) -> void:
	var focus := _basic_target(caster).cell
	var rows := _effects.rows(caster.definition.ultimate_id, "cast")
	var targets_by_row: Array = []
	var all: Array[CombatUnit] = []
	for row: Dictionary in rows:
		var targets := _effect_targets(caster, row, focus)
		targets_by_row.append(targets)
		for target in targets:
			if not target in all:
				all.append(target)
	if all.is_empty():
		all.append(caster)
	var cast := {"skill_id": caster.definition.ultimate_id}
	_link_chain(caster, cast)
	_emit("ultimate", caster, all, cast)
	var outcome := Outcome.new()
	for i in rows.size():
		_apply(caster, rows[i], targets_by_row[i], "ultimate", outcome)
	_strike_again(caster, rows, targets_by_row, outcome)
	var cost := caster.ultimate_cost
	caster.ultimate_cost = caster.max_energy
	_chain_power = 1.0
	cost -= mini(_held.get(caster.uid, 0), cost)
	_held.erase(caster.uid)
	_resolve(caster, outcome, -cost, "ultimate_cast")
	_share_energy(caster)


## By hand only: counts the chain this cast makes, and what it adds.
func _link_chain(caster: CombatUnit, event: Dictionary) -> void:
	if not by_hand or caster.side != "player":
		return
	_casts_done[caster.uid] = _casts_done.get(caster.uid, 0) + 1
	var follows := _chain > 0 and not _chain_uids.has(caster.uid) \
			and _step - _chain_step <= roundi(combo_window / tick)
	_chain = mini(_chain + 1, combo_max) if follows else 1
	_chain_step = _step
	if not follows:
		_chain_uids = {}
	_chain_uids[caster.uid] = true
	var blast := follows and _chain_element == BLAST[0] and caster.definition.element == BLAST[1]
	_chain_element = caster.definition.element
	_chain_power = combo_bonus * _chain + (blast_bonus if blast else 0.0)
	event["chain"] = _chain
	if blast:
		event["blast"] = true


## The tap that lets `unit` go now, if any.
func _is_tapped(unit: CombatUnit) -> bool:
	var taps: Array = casts.get(unit.uid, [])
	var used: int = _casts_done.get(unit.uid, 0)
	return used < taps.size() and float(taps[used]) < _t


## The living units an effect row affects. Enemy areas are centred on `focus` (the attacked or
## aimed cell). Ally areas are centred on the caster, except `single`: the ally with the lowest share
## of HP left.
func _effect_targets(caster: CombatUnit, row: Dictionary, focus: Vector2i) -> Array[CombatUnit]:
	var offensive: bool = row["side"] == OFFENSIVE_SIDE
	var pool := _living(_other(caster.side) if offensive else caster.side)
	var center := focus if offensive else caster.cell
	# A hit aimed at one enemy cannot find a hidden one; an area that covers its cell does.
	if offensive and row["shape"] == "single":
		pool = pool.filter(func(unit: CombatUnit) -> bool: return not unit.hidden)
	if not offensive and row["shape"] == "single":
		center = _most_hurt(pool).cell
	var targets: Array[CombatUnit] = []
	for cell in Grid.units_hit(row["shape"], center, caster.cell, _cells(pool)):
		targets.append(_at(pool, cell))
	return targets


func _apply(source: CombatUnit, row: Dictionary, targets: Array[CombatUnit], cause: String,
		outcome: Outcome) -> void:
	var value: float = row["value"]
	var power := roundi(_attack_of(source) * value)
	if cause == "ultimate":
		power = roundi(_per_mille(power, _skill_power(source)) * _chain_power)
		value *= _chain_power if row["type"] == SkillEffects.DAMAGE else 1.0
	var area := targets.filter(func(unit: CombatUnit) -> bool: return unit.is_alive()).size() > 1
	for target in targets:
		if not target.is_alive():
			continue
		if source.side != target.side:
			_reveal(target)
		match row["type"]:
			SkillEffects.DAMAGE:
				_damage(source, target, value, cause, outcome, area)
			SkillEffects.HEAL:
				var bonus := _bonus(source, Lineages.HEAL_BONUS)
				_heal(source, target, roundi(power * (1.0 + bonus)), cause)
			SkillEffects.SHIELD:
				# Skill power raises damage and healing only.
				var shield := roundi(_attack_of(source) * value)
				if shield > 0:
					target.shield += shield
					_emit("shield", source, [target], {"cause": cause, "amount": shield, "shield": target.shield})
			SkillEffects.STUN, SkillEffects.TAUNT:
				_apply_status(source, target, row["type"], row["duration"], cause)
			SkillEffects.ENERGY_DRAIN:
				outcome.drains.append([target, roundi(value)])


## A status already running is only refreshed when the new one lasts longer.
func _apply_status(source: CombatUnit, target: CombatUnit, status: String, duration: float,
		cause: String) -> void:
	if status == SkillEffects.STUN and target.boss_bonus.has(BossRules.STUN_IMMUNE):
		return
	if status == SkillEffects.STUN and target.dodges_control and source.side != target.side:
		target.dodges_control = false
		return
	if source.side != target.side and _rolls(_gear_value(target, "status_resist")):
		return
	var lasting := duration * (1000 + _gear_value(source, "effect_duration")) / 1000.0
	var ticks := maxi(1, roundi(lasting / tick))
	if target.has_status(status) and target.statuses[status]["until"] >= _step + ticks:
		return
	target.statuses[status] = {"until": _step + ticks, "cause": cause}
	_emit("status", source, [target], {
		"cause": cause, "status": status, "op": "apply", "duration": snappedf(ticks * tick, TIME_DECIMALS),
	})


func _resolve(source: CombatUnit, outcome: Outcome, source_energy: int, reason: String) -> void:
	_gain_energy(source, source, source_energy, reason)
	for target in outcome.damaged:
		if target.is_alive():
			_gain_energy(source, target, energy_hit, "hit_taken")
	for drain: Array in outcome.drains:
		if (drain[0] as CombatUnit).is_alive():
			_gain_energy(source, drain[0], -drain[1], "drain")
	for target in outcome.killed:
		_death(target, source)
	_check_phases()


## A taunting enemy the attacker can reach, whatever its target order; then the shared target of its
## lineage, if it can reach it; otherwise the target order of the attacker, within the targeting
## rules (CombatOrders, Grid).
func _basic_target(attacker: CombatUnit) -> CombatUnit:
	var foes := _living(_other(attacker.side)).filter(
			func(foe: CombatUnit) -> bool: return not foe.hidden)
	var stalker := attacker.definition.role == CombatOrders.STALKER_ROLE
	var reachable := Grid.reachable(_cells(foes), stalker)
	var taunting: Array[Vector2i] = []
	for cell in reachable:
		if _at(foes, cell).has_status(SkillEffects.TAUNT):
			taunting.append(cell)
	if not taunting.is_empty():
		return _at(foes, Grid.closest(attacker.cell, taunting))
	if attacker.synergy.has(Lineages.SHARED_TARGET):
		var pack: CombatUnit = _pack_targets.get(attacker.side)
		if pack != null and pack.is_alive() and pack.cell in reachable:
			return pack
	return CombatOrders.pick_target(attacker, foes)


func _order_allows_ultimate(caster: CombatUnit) -> bool:
	if by_hand and caster.side == "player":
		return _is_tapped(caster)
	return CombatOrders.allows_ultimate(caster, _side(caster.side), _side(_other(caster.side)),
			boss_threshold, ally_threshold)


## Deals one hit: ATK × multiplier × K / (K + DEF) × type chart, at least `damage_min`; the shield
## absorbs first. A cancelled hit deals 0 and gives no energy; lifesteal follows the damage.
func _damage(attacker: CombatUnit, target: CombatUnit, multiplier: float, cause: String,
		outcome: Outcome, area := false) -> void:
	var attack := attacker.definition
	var defence := target.definition
	var guard: float = target.boss_bonus.get(BossRules.BOSS_DEF, 0.0)
	var armour := defence.def * (1.0 + guard) \
			* (1000 - _gear_value(attacker, "armor_pierce")) / 1000.0
	var raw := _attack_of(attacker) * multiplier * defense_constant / (defense_constant + armour)
	var amount := maxi(damage_min, roundi(raw * _types.multiplier(attack.element, defence.element)))
	var cancelled := target.cancels_hit
	var dodged := false
	var crit := false
	if cancelled:
		target.cancels_hit = false
		amount = 0
	elif _rolls(_gear_value(target, "dodge")):
		dodged = true
		amount = 0
	else:
		amount = _gear_damage(attacker, target, amount, cause, area)
		if cause != "passive" and _rolls(_gear_value(attacker, "crit_chance")):
			crit = true
			amount = roundi(amount * _crit_multiplier)
	var absorbed := mini(target.shield, amount)
	var spared := _vigil_value(target, "cheat_death") > 0 and not _spared.has(target.uid) \
			and amount - absorbed >= target.hp
	if spared:
		_spared[target.uid] = true
		amount = absorbed + target.hp - 1
	var hp_before := target.hp
	target.shield -= absorbed
	target.take_damage(amount - absorbed)
	if target.side == "enemy":
		_score += absorbed + hp_before - target.hp
	var event := {
		"cause": cause, "amount": amount, "absorbed": absorbed, "hp": target.hp,
		"shield": target.shield, "effectiveness": _types.relation(attack.element, defence.element),
	}
	if crit:
		event["crit"] = true
	if dodged:
		event["dodged"] = true
	_emit("damage", attacker, [target], event)
	if spared:
		_heal(target, target, target.max_hp * _vigil_value(target, "cheat_death") / 1000, "vigil")
	if not cancelled and not dodged and not target in outcome.damaged:
		outcome.damaged.append(target)
	if not target.is_alive():
		target.statuses.clear()
		outcome.killed.append(target)
	var dealt := absorbed + hp_before - target.hp
	var vigil_stolen := dealt * _vigil_value(attacker, "lifesteal") / 1000
	if vigil_stolen > 0 and attacker.is_alive():
		_heal(attacker, attacker, vigil_stolen, "vigil")
	var stolen := roundi(dealt * _bonus(attacker, Lineages.LIFESTEAL))
	if stolen > 0:
		var source := "lineage" if attacker.synergy.has(Lineages.LIFESTEAL) \
				else "passive" if attacker.talent_effects.has(Lineages.LIFESTEAL) else "relic"
		_heal(attacker, attacker, stolen, source)


func _gain_energy(source: CombatUnit, target: CombatUnit, delta: int, reason: String) -> void:
	if delta > 0 and target.side == "player":
		delta = roundi(delta * (1.0 - _player_mods.get(BossRules.PLAYER_ENERGY_CUT, 0.0)))
	if by_hand and target.side == "player" and delta > 0:
		# What a full gauge cannot take waits for the next one.
		var over := maxi(target.energy + delta - target.max_energy, 0)
		_held[target.uid] = mini(_held.get(target.uid, 0) + over, target.max_energy)
	var before := target.energy
	target.add_energy(delta)
	if target.energy != before:
		_emit("energy", source, [target], {"reason": reason, "delta": target.energy - before, "energy": target.energy})


func _death(unit: CombatUnit, by: CombatUnit) -> void:
	_emit("death", unit, [], {"by": by.uid if by != null else null})
	_after_death(unit)
	# Nobody else left to aim at: the hidden enemy shows itself.
	var foes := _living("enemy")
	if foes.all(func(foe: CombatUnit) -> bool: return foe.hidden):
		for foe in foes:
			_reveal(foe)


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


# --- Storyteller gear (C1 version 6) -------------------------------------------------

func _setup_gear(input: Dictionary) -> void:
	_gear = {}
	var bonuses: Dictionary = input.get("storyteller", {})
	for side: String in bonuses:
		var effects := {}
		for unique: Dictionary in bonuses[side].get("unique", []):
			effects[unique["effect"]] = effects.get(unique["effect"], 0) + int(unique["value"])
		_gear[side] = {"main": bonuses[side].get("main", {}), "effects": effects, "element": ""}


## The element most present in each geared side; ties keep the first in the order of C2.
func _pick_main_elements() -> void:
	for side: String in _gear:
		var best := 0
		for element in MonsterDef.ELEMENTS:
			var count := _side(side).filter(
					func(unit: CombatUnit) -> bool: return unit.definition.element == element).size()
			if count > best:
				best = count
				_gear[side]["element"] = element


func _gear_value(unit: CombatUnit, effect: String) -> int:
	return _gear.get(unit.side, {}).get("effects", {}).get(effect, 0)


func _skill_power(unit: CombatUnit) -> int:
	return int(_gear.get(unit.side, {}).get("main", {}).get("skill_power", 0))


## One roll in a thousand, drawn only when `value` can succeed.
func _rolls(value: int) -> bool:
	return value > 0 and _rng.int_range(0, 999) < value


## The bonuses and reductions of the gear on a hit that lands, before the critical roll.
func _gear_damage(attacker: CombatUnit, target: CombatUnit, amount: int, cause: String,
		area: bool) -> int:
	if cause == "ultimate":
		amount = _per_mille(amount, _skill_power(attacker))
	if target.definition.is_boss or _boss_rules.is_titan(target.definition.id):
		amount = _per_mille(amount, _gear_value(attacker, "boss_damage"))
	if attacker.definition.element == _gear.get(attacker.side, {}).get("element", ""):
		amount = _per_mille(amount, _gear_value(attacker, "main_element_damage"))
	if area:
		amount = _per_mille(amount, -mini(_gear_value(target, "area_reduction"), 1000))
	return amount


func _regenerate_gear(step: int) -> void:
	var period := roundi(_gear_regen_seconds / tick)
	if period <= 0 or step % period != 0:
		return
	for unit in _living(""):
		var amount := unit.max_hp * _gear_value(unit, "regeneration") / 1000
		if amount > 0:
			_heal(unit, unit, amount, "gear")


static func _per_mille(amount: int, bonus: int) -> int:
	return (amount * (1000 + bonus) + 500) / 1000


# --- level rules (C1 version 9) ------------------------------------------------------

## `hidden` hides the last enemy of the team; `wind` counts the ticks between two swaps.
func _setup_level_rule(input: Dictionary) -> void:
	var rule: Dictionary = input.get("rule", {})
	_rule = rule.get("id", "")
	_rule_ticks = roundi(float(rule.get("value", 0)) / tick)
	var enemies := _side("enemy")
	if _rule == CombatLogValidator.RULE_HIDDEN and enemies.size() > 1:
		enemies.back().hidden = true
		_emit("hide", null, [enemies.back()])


func _apply_level_rule(step: int) -> void:
	if _rule == CombatLogValidator.RULE_HIDDEN and step == _rule_ticks:
		for unit in _living("enemy"):
			_reveal(unit)
	elif _rule == CombatLogValidator.RULE_WIND and _rule_ticks > 0 and step % _rule_ticks == 0:
		var moved := _living("player")
		for unit in moved:
			unit.cell.y = Grid.BACK - unit.cell.y
		if not moved.is_empty():
			_emit("wind", null, moved)


func _reveal(unit: CombatUnit) -> void:
	if unit.hidden:
		unit.hidden = false
		_emit("reveal", null, [unit])


# --- Veillée powers (C1 version 8) ---------------------------------------------------

## The stat and gear powers join the gear bonus of the player; the others are read where they act.
func _setup_vigil(input: Dictionary) -> void:
	_vigil = {}
	_spared = {}
	for power: Dictionary in input.get("vigil", []):
		_vigil[power["effect"]] = _vigil.get(power["effect"], 0) + int(power["value"])
	if _vigil.is_empty():
		return
	var gear: Dictionary = _gear.get("player", {"main": {}, "effects": {}, "element": ""})
	var main: Dictionary = gear["main"].duplicate()
	for stat: String in ["hp", "atk", "def", "spd"]:
		main[stat] = int(main.get(stat, 0)) + _vigil.get(stat, 0) + _vigil.get("all_stats", 0)
	gear["main"] = main
	for effect: String in CombatLogValidator.STORYTELLER_EFFECTS:
		if _vigil.has(effect):
			gear["effects"][effect] = gear["effects"].get(effect, 0) + _vigil[effect]
	_gear["player"] = gear


func _vigil_value(unit: CombatUnit, effect: String) -> int:
	return _vigil.get(effect, 0) if unit.side == "player" else 0


## Basic attacks also hit the enemies beside the target.
func _splash(attacker: CombatUnit, target: CombatUnit, outcome: Outcome) -> void:
	var share := _vigil_value(attacker, "splash")
	if share <= 0:
		return
	var foes := _living(_other(attacker.side))
	for cell in Grid.units_hit("adjacent", target.cell, attacker.cell, _cells(foes)):
		if cell != target.cell:
			_damage(attacker, _at(foes, cell), share / 1000.0, "vigil", outcome, true)


## The damage, healing and shields of an ultimate come a second time, at a share of their value.
func _strike_again(caster: CombatUnit, rows: Array, targets_by_row: Array, outcome: Outcome) -> void:
	var share := _vigil_value(caster, "double_ultimate")
	if share <= 0:
		return
	for i in rows.size():
		if rows[i]["type"] in [SkillEffects.DAMAGE, SkillEffects.HEAL, SkillEffects.SHIELD]:
			var again: Dictionary = rows[i].duplicate()
			again["value"] *= share / 1000.0
			_apply(caster, again, targets_by_row[i], "ultimate", outcome)


func _share_energy(caster: CombatUnit) -> void:
	var amount := _vigil_value(caster, "ultimate_share")
	for ally in _living(caster.side):
		if amount > 0 and ally != caster:
			_gain_energy(caster, ally, amount, "vigil")


func _after_death(dead: CombatUnit) -> void:
	for unit in _living("player"):
		var heal := unit.max_hp * _vigil_value(unit, "death_heal") / 1000
		if heal > 0:
			_heal(unit, unit, heal, "vigil")
		if dead.side == "player":
			_gain_energy(null, unit, _vigil_value(unit, "death_energy"), "vigil")


## Every few seconds each enemy loses a share of its max HP. True when the fight ended.
func _burn(step: int) -> bool:
	var share: int = _vigil.get("burn", 0)
	var period := roundi(_gear_regen_seconds / tick)
	if share <= 0 or period <= 0 or step % period != 0:
		return false
	for unit in _living("enemy"):
		var amount := unit.max_hp * share / 1000
		var absorbed := mini(unit.shield, amount)
		var hp_before := unit.hp
		unit.shield -= absorbed
		unit.take_damage(amount - absorbed)
		_score += absorbed + hp_before - unit.hp
		_emit("damage", null, [unit], {"cause": "vigil", "amount": amount, "absorbed": absorbed,
				"hp": unit.hp, "shield": unit.shield, "effectiveness": "neutral"})
		if not unit.is_alive():
			unit.statuses.clear()
			_death(unit, null)
	_check_phases()
	return _ended_by_ko()


# --- boss rules (C1 version 4) -------------------------------------------------------

## Marks the Titans, and applies the affix to them or to the player's team. False, with an error,
## for an unknown affix.
func _setup_boss_rules(input: Dictionary) -> bool:
	_player_mods = {}
	if int(input["version"]) < CombatLogValidator.BOSS_RULES_VERSION or _mode != "boss":
		return true
	var affix := {}
	if input.has("affix"):
		affix = _boss_rules.affix(input["affix"])
		if affix.is_empty():
			errors.append("input: unknown affix \"%s\"" % input["affix"])
			return false
		if (affix["effect"] as String).begins_with("player_"):
			_player_mods[affix["effect"]] = affix["value"]
	for unit in _side("enemy"):
		if not _boss_rules.is_titan(unit.definition.id):
			continue
		unit.phase = 1
		if not affix.is_empty() and (affix["effect"] as String).begins_with("boss_"):
			unit.boss_bonus[affix["effect"]] = affix["value"]
	return true


func _start_affix_shields() -> void:
	for unit in _side("enemy"):
		var share: float = unit.boss_bonus.get(BossRules.BOSS_SHIELD, 0.0)
		_start_shield(unit, roundi(unit.max_hp * share), "affix")


## Heals the Titans of the regeneration affix when its period has passed.
func _regenerate(step: int) -> void:
	var period := roundi(_boss_rules.regen_seconds / tick)
	if period <= 0 or step % period != 0:
		return
	for unit in _living("enemy"):
		var share: float = unit.boss_bonus.get(BossRules.BOSS_REGEN, 0.0)
		var before := unit.hp
		unit.heal(roundi(unit.max_hp * share * (1.0 - _heal_cut(unit.side))))
		if unit.hp > before:
			_emit("heal", null, [unit], {"cause": "affix", "amount": unit.hp - before, "hp": unit.hp})


## A living Titan whose HP fell to a threshold enters the next phase and gains its bonus.
func _check_phases() -> void:
	for unit in _living("enemy"):
		for row: Dictionary in _boss_rules.phases():
			if unit.phase == row["phase"] - 1 and unit.hp <= unit.max_hp * row["threshold"]:
				unit.phase = row["phase"]
				unit.boss_bonus[row["effect"]] = unit.boss_bonus.get(row["effect"], 0.0) + row["value"]
				_emit("phase", unit, [], {"phase": unit.phase})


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
			definition = _fighting_definition(definition, level, spec)
			if definition == null:
				continue
			var chosen: Array = spec.get("talents", [])
			if not _check_talents(definition, chosen):
				continue
			var talented := chosen.any(func(id: Variant) -> bool: return id != null)
			if talented:
				definition = _talents.boosted(definition, chosen)
			var main: Dictionary = _gear.get(side, {}).get("main", {})
			var stats := {}
			for stat: String in ["hp", "atk", "def", "spd"]:
				stats[stat] = _per_mille(definition.get(stat), int(main.get(stat, 0)))
			definition = definition.with_stats(stats)
			var unit := CombatUnit.new(definition, _catalog.energy_max)
			# A Veillée run carries HP from one fight to the next (C1 version 8).
			unit.hp = maxi(1, unit.max_hp * int(spec.get("health", 1000)) / 1000)
			if talented:
				unit.talent_effects = _talents.combat_effects(definition.role, chosen)
			if not _check_unique(spec.get("relics", [])):
				continue
			if _uniques != null:
				unit.relic_effects = _uniques.effects_of(spec.get("relics", []))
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


## The stats of a unit at its level, with its awakening stars and relics (C1 version 2). Null, with
## an error, when it has some and the upgrade tables are missing.
func _fighting_definition(definition: MonsterDef, level: int, spec: Dictionary) -> MonsterDef:
	var stars := int(spec.get("stars", 0))
	var relics: Array = []
	for relic: Variant in spec.get("relics", []):
		if relic != null and relic.has("stat"):
			relics.append({"stat": relic["stat"], "plus": int(relic["plus"])})
	if stars == 0 and relics.is_empty():
		return definition.at_level(level, stat_growth)
	if _upgrades == null:
		errors.append("input: the awakening and relic_stats tables are needed for upgraded units")
		return null
	return _upgrades.combat_definition(definition,
			{"level": level, "stars": stars, "relics": relics}, stat_growth)


## True when every chosen talent is one of the unit's role at its tier (contract C1 version 3).
## Otherwise the reason goes to `errors`.
func _check_talents(definition: MonsterDef, chosen: Array) -> bool:
	var valid := true
	for i in chosen.size():
		if chosen[i] == null:
			continue
		if _talents == null:
			errors.append("input: the talent tables are needed for a talent")
			return false
		if not chosen[i] in _talents.options(definition.role, i + 1):
			errors.append("input: \"%s\" is not a tier %d talent of a %s" % [chosen[i], i + 1, definition.role])
			valid = false
	return valid


## True when the unique relic among `relics`, if any, is one of the data.
func _check_unique(relics: Array) -> bool:
	for relic: Variant in relics:
		if relic != null and relic.has("unique") \
				and (_uniques == null or not _uniques.has(relic["unique"])):
			errors.append("input: unknown unique relic \"%s\"" % relic["unique"])
			return false
	return true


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


## The unit with the lowest share of HP left; ties keep the first in uid order.
static func _most_hurt(units: Array[CombatUnit]) -> CombatUnit:
	var worst := units[0]
	for unit in units:
		if unit.hp * worst.max_hp < worst.hp * unit.max_hp:
			worst = unit
	return worst


static func _other(side: String) -> String:
	return "enemy" if side == "player" else "player"


## Fuller gauge first, then higher SPD, then the seeded rank.
static func _acts_before(a: CombatUnit, b: CombatUnit) -> bool:
	if a.gauge != b.gauge:
		return a.gauge > b.gauge
	if a.definition.spd != b.definition.spd:
		return a.definition.spd > b.definition.spd
	return a.tie_rank < b.tie_rank
