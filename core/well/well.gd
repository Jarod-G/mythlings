class_name Well
extends RefCounted
## The Well of Oblivion (E5-3, GDD §2): the floors of `well_floors.csv`, climbed one at a time from
## Storyteller Rank `mode_unlocks` "well". A floor is a placement puzzle: its seed is its number, so
## the same team on the same cells always gives the same fight. Guardian floors (the ones with a
## reward) pay it once and roll the capture of their legendary. Progress lives in PlayerState.

## DataLoader tables the Well needs on top of the engine's.
const OWN_TABLES: Array[String] = ["well_floors", "capture", "mode_unlocks", "quests",
		"economy", "catchup_wind", "friendship"]
const MODE := "well"
const GUARDIAN_EVERY := 10
## The one leaderboard period of the Well (C4 §1).
const PERIOD := "all"
const TEAM_SIZE := 5

var _engine: CombatEngine
var _dailies: Dailies  # null without the quest tables
var _friendship: Friendship  # null without its table
var _catch_up: CatchUp
## The server's reference rank, 0 while unknown: it drives the Wind of the Ancients (gold).
var reference_rank := 0
var _catalog: MonsterCatalog
var _capture: CaptureRules
var _unlocks: UnlockRules
var _power: TeamPower
var _thread_floor := 0
var _thread_guardian := 0
var _floors: Array[Dictionary] = []  # index = floor - 1


## `tables` holds the DataLoader tables of CombatEngine.TABLES and OWN_TABLES. The tower stops at
## the first missing or invalid floor; every problem goes to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var economy: Dictionary = tables.get("economy", {})
	_thread_floor = int(economy.get("mist_thread_well_floor", {}).get("value", 0))
	_thread_guardian = int(economy.get("mist_thread_well_guardian", {}).get("value", 0))
	_engine = CombatEngine.new(loader, tables)
	_catch_up = CatchUp.new(loader, tables.get("catchup_wind", {}))
	if tables.has("quests"):
		_dailies = Dailies.new(loader, tables)
	if tables.has("friendship"):
		_friendship = Friendship.new(loader, tables)
	_catalog = MonsterCatalog.new(loader, tables.get("monsters", {}), tables.get("skills", {}),
			tables.get("balance", {}))
	_capture = CaptureRules.new(loader, tables.get("capture", {}))
	_unlocks = UnlockRules.new(loader, tables.get("mode_unlocks", {}))
	_power = TeamPower.new(loader, tables)
	for row: Dictionary in tables.get("well_floors", {}).values():
		var parsed := _parse_floor(loader, row, _floors.size() + 1)
		if parsed.is_empty():
			break
		_floors.append(parsed)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Well:
	var tables := {}
	for table: String in CombatEngine.TABLES + OWN_TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return Well.new(loader, tables)


## The Wind of the Ancients factor `state` gets now, 1 when there is none.
func wind(state: PlayerState) -> float:
	return _catch_up.multiplier(state.get_storyteller_rank(), reference_rank)


func floor_count() -> int:
	return _floors.size()


## Copy of a floor, {} if there is none: {floor, enemy_level, guardian,
## enemies: [{monster_id, row, col}], gold, mist_shards, capture (monster id or "")}.
func get_floor(number: int) -> Dictionary:
	return _floors[number - 1].duplicate(true) if number >= 1 and number <= _floors.size() else {}


func is_open(state: PlayerState) -> bool:
	return _unlocks.is_unlocked(MODE, state.get_storyteller_rank(), 0)


## The floor to fight, 0 once the last one is cleared.
func next_floor(state: PlayerState) -> int:
	var number := state.get_well_floor() + 1
	return number if number <= _floors.size() else 0


## The C1 input of floor `number` for `team` (the C3 team format, owned monsters), with each
## monster's level, stars, relics and talents.
func combat_input(number: int, team: Array, state: PlayerState) -> Dictionary:
	var data := get_floor(number)
	if data.is_empty():
		return {}
	var player := []
	for spec: Dictionary in team:
		var unit := spec.duplicate(true)
		var owned := state.get_monster(unit["monster_id"])
		for key: String in ["level", "stars", "relics", "talents"]:
			unit[key] = owned.get(key)
		player.append(unit)
	var enemy := []
	for spec: Dictionary in data["enemies"]:
		var unit := spec.duplicate()
		unit["level"] = data["enemy_level"]
		enemy.append(unit)
	var input := {"version": CombatLogValidator.input_version(player, 3), "mode": "tower",
			"seed": number, "teams": {"player": player, "enemy": enemy}}
	CombatLogValidator.add_storyteller(input, state.get_storyteller_bonus())
	return input


## Fights the next floor with `team` and applies a win to `state`; `rng` only rolls the capture of a
## Guardian floor. Returns {errors, floor, input, log, won, gold, mist_shards, capture,
## submission}; `errors`
## non-empty means nothing was fought. A defeat changes nothing. A win also gives its `submission`
## (contract C4 §3), {} otherwise.
func fight(state: PlayerState, team: Array, rng: Rng, now: int) -> Dictionary:
	var number := next_floor(state)
	var result := {"errors": PackedStringArray(), "floor": number, "input": {}, "log": {},
			"won": false, "gold": 0, "mist_shards": 0, "capture": {}, "submission": {}}
	if not is_open(state):
		result["errors"].append("the Well opens at rank %d" % _unlocks.required_rank(MODE))
	if number == 0:
		result["errors"].append("every floor is cleared")
	for unit: Dictionary in team:
		if not state.owns(unit.get("monster_id", "")):
			result["errors"].append("monster \"%s\" is not owned" % unit.get("monster_id", ""))
	if not result["errors"].is_empty():
		return result
	var input := combat_input(number, team, state)
	var combat_log := _engine.simulate(input)
	if combat_log.is_empty():
		result["errors"].append_array(_engine.errors)
		return result
	result["input"] = input
	result["log"] = combat_log
	state.record_duos(HiddenLinks.seen_in(combat_log), now)
	result["won"] = combat_log["events"][-1]["winner"] == "player"
	if not result["won"]:
		if _friendship:
			result["hearts"] = _friendship.after_log(state, input, combat_log, now)
		return result
	var data: Dictionary = _floors[number - 1]
	result["gold"] = _catch_up.boost(data["gold"], state.get_storyteller_rank(), reference_rank)
	result["mist_shards"] = data["mist_shards"]
	state.batch(func() -> void:
		state.clear_well_floor(number, result["gold"], data["mist_shards"], now,
				_thread_floor + (_thread_guardian if data["guardian"] else 0))
		if data["guardian"]:
			result["capture"] = state.roll_capture(_catalog.get_def(data["capture"]), _capture,
					true, rng, now)
		if _dailies:
			_dailies.record_fight(state, input, combat_log, now)
		if _friendship:
			result["hearts"] = _friendship.after_log(state, input, combat_log, now))
	result["submission"] = _submission(input, state)
	return result


## The C4 submission of the best floor with the saved team, for a floor cleared but never sent: {}
## before the first floor or without a team of 5.
func best_floor_submission(state: PlayerState) -> Dictionary:
	var number := state.get_well_floor()
	var team := state.get_team()
	if number == 0 or team.size() != TEAM_SIZE:
		return {}
	var input := combat_input(number, team, state)
	return {} if input.is_empty() else _submission(input, state)


## The Well does not count tries: `attempts` is always 1.
func _submission(input: Dictionary, state: PlayerState) -> Dictionary:
	var team: Array = input["teams"]["player"]
	return {"mode": MODE, "period": PERIOD, "score": input["seed"], "team": team.duplicate(true),
			"team_power": _power.of(state, team), "attempts": 1, "seed": input["seed"]}


## The floor of a CSV row, which must be floor `number`, or {} with the reasons in `loader.errors`.
func _parse_floor(loader: DataLoader, row: Dictionary, number: int) -> Dictionary:
	var problems: PackedStringArray = []
	if row["floor"] != number:
		problems.append("expected floor %d" % number)
	if row["enemy_level"] < 1 or row["gold"] < 0 or row["mist_shards"] < 0:
		problems.append("enemy_level must be > 0, rewards >= 0")
	var enemies := EnemyTeam.parse(row["enemies"], _catalog, problems)
	var guardian: bool = number % GUARDIAN_EVERY == 0
	var capture: String = row["capture"]
	if guardian != (capture != "") or (capture != "" and not _catalog.has(capture)):
		problems.append("a Guardian floor, and only it, names the monster it can capture")
	if not problems.is_empty():
		for problem in problems:
			loader.errors.append("well_floors: %s: %s" % [row["id"], problem])
		return {}
	var parsed := row.duplicate()
	parsed.erase("id")
	parsed["enemies"] = enemies
	parsed["guardian"] = guardian
	return parsed
