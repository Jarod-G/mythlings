class_name Echo
extends RefCounted
## The Daily Echo (E6-6, GDD §2): one boss per game day, in the order of `echo_bosses.csv`, open at
## the Storyteller Rank of `mode_unlocks` "echo". A few attempts a day, each scored by the damage
## dealt until the time limit and paid in essences of the boss element. The seed is the day, so a
## team scores the same for every player. Progress lives in PlayerState.

## DataLoader tables the Echo needs on top of the engine's.
# Day and week numbers are whole: integer divisions are meant.
@warning_ignore_start("integer_division")

const OWN_TABLES: Array[String] = ["echo_bosses", "economy", "mode_unlocks", "quests",
		"friendship"]
const MODE := "echo"
const ATTEMPTS_ID := "echo_daily_attempts"
## The boss stands in the middle of the front row.
const BOSS_CELL := Vector2i(1, 0)
const DAY_SECONDS := 86400

var _engine: CombatEngine
var _dailies: Dailies  # null without the quest tables
var _friendship: Friendship  # null without its table
var _power: TeamPower
var _unlocks: UnlockRules
var _bosses: Array[Dictionary] = []
var _thread_attempt := 0
var _attempts := 0


## `tables` holds the DataLoader tables of CombatEngine.TABLES and OWN_TABLES. Invalid bosses are
## skipped; every problem goes to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	_engine = CombatEngine.new(loader, tables)
	if tables.has("quests"):
		_dailies = Dailies.new(loader, tables)
	if tables.has("friendship"):
		_friendship = Friendship.new(loader, tables)
	_power = TeamPower.new(loader, tables)
	_unlocks = UnlockRules.new(loader, tables.get("mode_unlocks", {}))
	var economy: Dictionary = tables.get("economy", {})
	_thread_attempt = int(economy.get("mist_thread_echo_attempt", {}).get("value", 0))
	if economy.has(ATTEMPTS_ID):
		_attempts = int(economy[ATTEMPTS_ID]["value"])
	else:
		loader.errors.append("economy: missing value \"%s\"" % ATTEMPTS_ID)
	var enemies: Dictionary = tables.get("enemies", {})
	for row: Dictionary in tables.get("echo_bosses", {}).values():
		var enemy: Dictionary = enemies.get(row["id"], {})
		if not enemy.get("is_boss", false) or row["level"] < 1 or row["essences"] <= 0:
			loader.errors.append("echo_bosses: invalid boss \"%s\"" % row["id"])
			continue
		_bosses.append({"boss_id": row["id"], "element": enemy["element"], "level": row["level"],
				"essences": row["essences"]})


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Echo:
	var tables := {}
	for table: String in CombatEngine.TABLES + OWN_TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return Echo.new(loader, tables)


## The Echo of a game day ("YYYY-MM-DD"): {boss_id, element, level, essences (per attempt)}, {}
## for an invalid day.
func of_day(day: String) -> Dictionary:
	if _bosses.is_empty() or not PlayerState.is_day(day):
		return {}
	return _bosses[posmod(_day_number(day), _bosses.size())].duplicate()


func is_open(state: PlayerState) -> bool:
	return _unlocks.is_unlocked(MODE, state.get_storyteller_rank(), 0)


## Attempts given each day.
func daily_attempts() -> int:
	return _attempts


## Attempts left on the game day `day`.
func attempts_left(state: PlayerState, day: String) -> int:
	return maxi(_attempts - state.get_echo(day)["attempts"], 0)


## Power of a team (C3 team format) for the leaderboard tie-break.
func team_power(state: PlayerState, team: Array) -> int:
	return _power.of(state, team)


## One attempt with `team` (C3 team format, owned monsters) on the game day of `now`. Returns
## {errors, day, element, input, log, score, essences, submission (contract C4 §3)}; `errors`
## non-empty means nothing was fought and `state` is unchanged.
func fight(state: PlayerState, team: Array, now: int) -> Dictionary:
	var day := GameDay.of(now)
	var today := of_day(day)
	var result := {"errors": PackedStringArray(), "day": day, "element": today.get("element", ""),
			"input": {}, "log": {}, "score": 0, "essences": 0, "submission": {}}
	if today.is_empty():
		result["errors"].append("no Echo today")
		return result
	if not is_open(state):
		result["errors"].append("the Echo opens at rank %d" % _unlocks.required_rank(MODE))
	if day < state.get_echo_day():
		result["errors"].append("the clock is behind the last attempt")
	elif attempts_left(state, day) <= 0:
		result["errors"].append("no attempt left today")
	for unit: Dictionary in team:
		if not state.owns(unit.get("monster_id", "")):
			result["errors"].append("monster \"%s\" is not owned" % unit.get("monster_id", ""))
	if not result["errors"].is_empty():
		return result
	var input := _combat_input(state, team, today, _day_number(day))
	var combat_log := _engine.simulate(input)
	if combat_log.is_empty():
		result["errors"].append_array(_engine.errors)
		return result
	state.record_duos(HiddenLinks.seen_in(combat_log), now)
	var score: int = combat_log["events"][-1]["score"]
	var power := team_power(state, team)
	state.batch(func() -> void:
		state.record_echo_attempt(day, score, today["element"], today["essences"], now,
				_thread_attempt)
		if _dailies:
			_dailies.record_fight(state, input, combat_log, now)
		if _friendship:
			result["hearts"] = _friendship.after_log(state, input, combat_log, now))
	result["input"] = input
	result["log"] = combat_log
	result["score"] = score
	result["essences"] = today["essences"]
	result["submission"] = {"mode": MODE, "period": day, "score": score,
			"team": input["teams"]["player"].duplicate(true), "team_power": power,
			"attempts": state.get_echo(day)["attempts"], "seed": input["seed"]}
	return result


func _combat_input(state: PlayerState, team: Array, today: Dictionary, fight_seed: int) -> Dictionary:
	var player := []
	for spec: Dictionary in team:
		var unit := spec.duplicate(true)
		var owned := state.get_monster(unit["monster_id"])
		for key: String in ["level", "stars", "relics", "talents"]:
			unit[key] = owned[key]
		player.append(unit)
	var boss := {"monster_id": today["boss_id"], "source": "enemies", "level": today["level"],
			"row": BOSS_CELL.y, "col": BOSS_CELL.x}
	var input := {"version": CombatLogValidator.input_version(player, 3), "mode": "boss",
			"seed": fight_seed, "teams": {"player": player, "enemy": [boss]}}
	CombatLogValidator.add_storyteller(input, state.get_storyteller_bonus())
	return input


## Days since 1970-01-01 of a game day.
static func _day_number(day: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(day)) / DAY_SECONDS
