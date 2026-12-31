class_name Vigil
extends RefCounted
## La Veillée (#1039, GDD §2): a run of fights with one team whose HP carries over, one power out of
## three after each won fight, the last fight a boss. Enemy teams are those of campaign levels of the
## open regions. Same seed + same choices = same run. Progress lives in PlayerState (C3 §21).

## DataLoader tables the Veillée needs on top of the campaign's.
const OWN_TABLES: Array[String] = ["vigil_powers"]
## A power can be taken twice.
const POWER_LEVEL_MAX := 2
## Fewest enemies of a campaign level for its team to be met in a run.
const MIN_FOES := 4
const FULL_HEALTH := 1000
const KINDS: Array[String] = ["simple", "rule", "team"]
const BALANCE_PREFIX := "vigil_"
const BALANCE_KEYS: Array[String] = ["open_level", "fights", "level_offset", "level_step",
		"boss_level_bonus", "health_regain", "health_revive", "offer_size", "reward_share",
		"boss_reward_share", "fragments", "daily_multiplier"]

var _engine: CombatEngine
var _campaign: Campaign
var _catalog: MonsterCatalog
var _leveling: Leveling
var _powers := {}  # id -> row
var _rules := {}  # BALANCE_KEYS -> value


## `tables` holds the DataLoader tables of CombatEngine.TABLES, Campaign.OWN_TABLES and OWN_TABLES.
## Invalid powers are skipped; every problem goes to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var balance: Dictionary = tables.get("balance", {})
	_engine = CombatEngine.new(loader, tables)
	_campaign = Campaign.new(loader, tables)
	_catalog = MonsterCatalog.new(loader, tables.get("monsters", {}), tables.get("skills", {}), balance)
	_leveling = Leveling.new(loader, balance)
	for key in BALANCE_KEYS:
		if not balance.has(BALANCE_PREFIX + key):
			loader.errors.append("balance: missing value \"%s%s\"" % [BALANCE_PREFIX, key])
		_rules[key] = float(balance.get(BALANCE_PREFIX + key, {}).get("value", 0.0))
	for row: Dictionary in tables.get("vigil_powers", {}).values():
		if not row["kind"] in KINDS or not row["effect"] in CombatLogValidator.VIGIL_EFFECTS \
				or row["value"] < 1 or row["upgrade"] <= row["value"] or row["upgrade"] > 1000:
			loader.errors.append("vigil_powers: invalid power \"%s\"" % row["id"])
			continue
		_powers[row["id"]] = row


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Vigil:
	var tables := {}
	for table: String in CombatEngine.TABLES + Campaign.OWN_TABLES + OWN_TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return Vigil.new(loader, tables)


func is_open(state: PlayerState) -> bool:
	var ids := _campaign.level_ids()
	var index := int(_rules["open_level"]) - 1
	return index >= 0 and index < ids.size() and state.get_level_stars(ids[index]) > 0


func power_ids() -> PackedStringArray:
	return PackedStringArray(_powers.keys())


## Copy of a power {id, kind, effect, value, upgrade, need, count}, {} if unknown.
func power(id: String) -> Dictionary:
	return _powers.get(id, {}).duplicate()


## The run in progress (C3 §21), {} without one.
func run(state: PlayerState) -> Dictionary:
	return state.get_vigil()["run"]


func fight_count() -> int:
	return int(_rules["fights"])


## True when the first finished run of `day` is still to be paid triple.
func daily_bonus_left(state: PlayerState, day: String) -> bool:
	return state.get_vigil()["paid_day"] != day


## Starts a run with `team` (C3 team format, 5 owned monsters), replacing none: a run in progress
## must be finished or abandoned first. Returns the reasons it was refused.
func start(state: PlayerState, team: Array, run_seed: int, now: int) -> PackedStringArray:
	var errors: PackedStringArray = []
	if not is_open(state):
		errors.append("the vigil is not open")
	if not run(state).is_empty():
		errors.append("a run is already in progress")
	if team.size() != CombatLogValidator.PLAYER_TEAM_SIZE:
		errors.append("a run needs %d monsters" % CombatLogValidator.PLAYER_TEAM_SIZE)
	var levels := 0
	var health := {}
	for unit: Dictionary in team:
		var id: String = unit.get("monster_id", "")
		var owned := state.get_monster(id)
		if owned.is_empty() or health.has(id):
			errors.append("\"%s\" is not an owned monster, once" % id)
			continue
		levels += int(owned["level"])
		health[id] = FULL_HEALTH
	var foes := _draw_foes(state, run_seed)
	if foes.size() < fight_count():
		errors.append("not enough enemy teams in the open regions")
	if not errors.is_empty():
		return errors
	var vigil := state.get_vigil()
	vigil["run"] = {"seed": run_seed, "level": roundi(float(levels) / team.size()),
			"team": team.duplicate(true), "foes": foes, "fight": 0, "health": health,
			"powers": {}, "offer": [], "gold": 0, "souls": 0, "fragments": {}}
	if not state.set_vigil(vigil, now):
		errors.append("the run cannot be saved")
	return errors


## Ends the run in progress; its rewards are already credited.
func abandon(state: PlayerState, now: int) -> void:
	var vigil := state.get_vigil()
	vigil["run"] = {}
	state.set_vigil(vigil, now)


## Takes the offered power `id`. False, with no change, when it is not offered.
func choose(state: PlayerState, id: String, now: int) -> bool:
	var vigil := state.get_vigil()
	var current: Dictionary = vigil["run"]
	if current.is_empty() or not id in current["offer"]:
		return false
	current["powers"][id] = int(current["powers"].get(id, 0)) + 1
	current["offer"] = []
	return state.set_vigil(vigil, now)


## The level of the enemies of the next fight of the run.
func enemy_level(current: Dictionary) -> int:
	var bonus: float = _rules["boss_level_bonus"] if _is_boss(current) else 0.0
	return maxi(1, int(current["level"]) + roundi(_rules["level_offset"]
			+ _rules["level_step"] * int(current["fight"]) + bonus))


## The C1 input of the next fight, {} without a run.
func combat_input(state: PlayerState) -> Dictionary:
	var current := run(state)
	if current.is_empty():
		return {}
	var player := []
	for unit: Dictionary in current["team"]:
		var spec := unit.duplicate(true)
		var owned := state.get_monster(spec["monster_id"])
		for key: String in ["level", "stars", "relics", "talents"]:
			spec[key] = owned[key]
		spec["health"] = int(current["health"][spec["monster_id"]])
		player.append(spec)
	var enemy := []
	var foes: Array = _campaign.level(current["foes"][int(current["fight"])]).get("enemies", [])
	for foe: Dictionary in foes:
		var spec := foe.duplicate()
		spec["level"] = enemy_level(current)
		enemy.append(spec)
	var powers := []
	for id: String in current["powers"]:
		if _powers.has(id):
			var key := "value" if int(current["powers"][id]) == 1 else "upgrade"
			powers.append({"effect": _powers[id]["effect"], "value": _powers[id][key]})
	var input := {"version": CombatLogValidator.VIGIL_VERSION, "mode": "tower",
			"seed": _sub_seed(int(current["seed"]), "fight", int(current["fight"])),
			"teams": {"player": player, "enemy": enemy}, "vigil": powers}
	CombatLogValidator.add_storyteller(input, state.get_storyteller_bonus())
	return input


## Plays the next fight of the run on the game day `day` and applies its outcome in one change:
## rewards, HP and the next offer after a win, the end of the run after a defeat or the boss.
## Returns {errors, input, log, won, ended, gold, souls, fragments, bonus (the daily triple, in the
## same shape)}; `errors` non-empty means nothing was fought.
func fight(state: PlayerState, day: String, now: int) -> Dictionary:
	var result := {"errors": PackedStringArray(), "input": {}, "log": {}, "won": false,
			"ended": false, "gold": 0, "souls": 0, "fragments": {}, "bonus": {}}
	var vigil := state.get_vigil()
	var current: Dictionary = vigil["run"]
	if current.is_empty():
		result["errors"].append("no run in progress")
	elif not current["offer"].is_empty():
		result["errors"].append("a power must be chosen first")
	if not PlayerState.is_day(day):
		result["errors"].append("\"%s\" is not a game day" % day)
	if not result["errors"].is_empty():
		return result
	var input := combat_input(state)
	var combat_log := _engine.simulate(input)
	if combat_log.is_empty():
		result["errors"].append_array(_engine.errors)
		return result
	result["input"] = input
	result["log"] = combat_log
	result["won"] = combat_log["events"].back()["winner"] == "player"
	var boss := _is_boss(current)
	result["ended"] = boss or not result["won"]
	state.batch(func() -> void:
		state.record_duos(HiddenLinks.seen_in(combat_log), now)
		if result["won"]:
			_reward(state, current, input, result, boss, now)
			_carry_health(current, combat_log)
			current["fight"] = int(current["fight"]) + 1
			if not boss:
				current["offer"] = _draw_offer(current)
			elif vigil["paid_day"] != day:
				result["bonus"] = _pay_bonus(state, current, now)
				vigil["paid_day"] = day
		if result["ended"]:
			vigil["run"] = {}
		state.set_vigil(vigil, now))
	return result


# --- internals -----------------------------------------------------------------------

func _is_boss(current: Dictionary) -> bool:
	return int(current["fight"]) >= fight_count() - 1


## One campaign level id per fight: distinct full teams of the open regions, the last a Guardian.
func _draw_foes(state: PlayerState, run_seed: int) -> Array:
	var normal := []
	var guardians := []
	for region: String in _campaign.regions():
		if not _campaign.is_region_open(region, state):
			continue
		for id: String in _campaign.region_level_ids(region):
			var data := _campaign.level(id)
			if data["guardian"]:
				guardians.append(id)
			elif data["enemies"].size() >= MIN_FOES:
				normal.append(id)
	var rng := Rng.new(_sub_seed(run_seed, "foes", 0))
	rng.shuffle(normal)
	var foes := normal.slice(0, fight_count() - 1)
	if not guardians.is_empty():
		foes.append(rng.pick(guardians))
	return foes


## The powers still to be had by this team: not taken twice, team powers only for the team asked.
func _draw_offer(current: Dictionary) -> Array:
	var pool := []
	for id: String in _powers:
		if int(current["powers"].get(id, 0)) < POWER_LEVEL_MAX \
				and _team_meets(current["team"], _powers[id]):
			pool.append(id)
	Rng.new(_sub_seed(int(current["seed"]), "offer", int(current["fight"]))).shuffle(pool)
	return pool.slice(0, int(_rules["offer_size"]))


## `need` is "" (none), "element:<id>", "role:<id>" (at least `count` monsters) or "elements" (at
## least `count` different elements).
func _team_meets(team: Array, row: Dictionary) -> bool:
	if row["need"] == "":
		return true
	var defs := team.map(func(unit: Dictionary) -> MonsterDef:
		return _catalog.get_def(unit["monster_id"]))
	var parts: PackedStringArray = (row["need"] as String).split(":")
	if parts[0] == "elements":
		var seen := {}
		for def: MonsterDef in defs:
			seen[def.element] = true
		return seen.size() >= row["count"]
	return defs.filter(func(def: MonsterDef) -> bool:
		return def.get(parts[0]) == parts[1]).size() >= row["count"]


## HP left after a won fight, plus the regain; a fallen monster comes back at the revive share.
func _carry_health(current: Dictionary, combat_log: Dictionary) -> void:
	var units := {}  # uid -> {monster_id, hp, max_hp}
	for event: Dictionary in combat_log["events"]:
		if event["type"] == "spawn" and event["actor"]["side"] == "player":
			units[event["actor"]["uid"]] = {"monster_id": event["monster_id"],
					"hp": event["hp"], "max_hp": event["max_hp"]}
		elif event["type"] in ["damage", "heal"] and units.has(event["targets"][0]["uid"]):
			units[event["targets"][0]["uid"]]["hp"] = event["hp"]
	for unit: Dictionary in units.values():
		var health := int(_rules["health_revive"])
		if int(unit["hp"]) > 0:
			health = mini(FULL_HEALTH, int(unit["hp"]) * FULL_HEALTH / int(unit["max_hp"])
					+ int(_rules["health_regain"]))
		current["health"][unit["monster_id"]] = maxi(1, health)


## Gold and Souls from the best campaign level won, and fragments of one monster of the fight.
func _reward(state: PlayerState, current: Dictionary, input: Dictionary, result: Dictionary,
		boss: bool, now: int) -> void:
	var best := {"gold": 0, "souls": 0}
	for id: String in _campaign.level_ids():
		if state.get_level_stars(id) > 0:
			best = _campaign.level(id)
	var share: float = _rules["boss_reward_share" if boss else "reward_share"]
	var rng := Rng.new(_sub_seed(int(current["seed"]), "reward", int(current["fight"])))
	var met: Dictionary = rng.pick(input["teams"]["enemy"])
	result["gold"] = roundi(best["gold"] * share)
	result["souls"] = roundi(best["souls"] * share)
	result["fragments"] = {met["monster_id"]: int(_rules["fragments"])}
	_credit(state, result["gold"], result["souls"], result["fragments"], now)
	current["gold"] = int(current["gold"]) + result["gold"]
	current["souls"] = int(current["souls"]) + result["souls"]
	for monster_id: String in result["fragments"]:
		current["fragments"][monster_id] = int(current["fragments"].get(monster_id, 0)) \
				+ result["fragments"][monster_id]


## What the daily multiplier adds to a finished run.
func _pay_bonus(state: PlayerState, current: Dictionary, now: int) -> Dictionary:
	var extra := int(_rules["daily_multiplier"]) - 1
	var fragments := {}
	for monster_id: String in current["fragments"]:
		fragments[monster_id] = int(current["fragments"][monster_id]) * extra
	var bonus := {"gold": int(current["gold"]) * extra, "souls": int(current["souls"]) * extra,
			"fragments": fragments}
	_credit(state, bonus["gold"], bonus["souls"], fragments, now)
	return bonus


func _credit(state: PlayerState, gold: int, souls: int, fragments: Dictionary, now: int) -> void:
	if gold > 0:
		state.add_currency("gold", gold, now)
	if souls > 0:
		state.grant_win_souls(souls, _leveling, now)
	for monster_id: String in fragments:
		state.add_fragments(monster_id, fragments[monster_id], now)


static func _sub_seed(run_seed: int, use: String, index: int) -> int:
	return hash("vigil|%d|%s|%d" % [run_seed, use, index]) & 0x7fffffff
