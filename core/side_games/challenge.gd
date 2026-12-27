class_name Challenge
extends RefCounted
## The "Défi du Conteur" (E17-5, #657): one combat puzzle a game day, the same for everyone. The
## team, its level and stars come from `side_challenges.csv` (no gear, relics, talents or
## Storyteller bonus); the player only places it and gives orders. A turn is a started second of
## the fight. Progress lives in PlayerState (C3 §7).

# Day numbers are whole: integer divisions are meant.
@warning_ignore_start("integer_division")

const GAME_ID := "challenge"
const DAY_SECONDS := 86400
const MODE := "tower"
## What a challenge row may pay, by the PlayerState currency id.
const REWARD_COLUMNS: Array[String] = ["cloth", "awakening_shards"]
const BONUS_CURRENCY := "mist_thread"

var _friendship: Friendship  # null without its table
var _engine: CombatEngine
var _challenges: Array[Dictionary] = []


## `tables` holds the CombatEngine tables and "side_challenges".
func _init(loader: DataLoader, tables: Dictionary) -> void:
	_engine = CombatEngine.new(loader, tables)
	if tables.has("friendship"):
		_friendship = Friendship.new(loader, tables)
	var catalog := MonsterCatalog.new(loader, tables.get("monsters", {}),
			tables.get("skills", {}), tables.get("balance", {}))
	for row: Dictionary in tables.get("side_challenges", {}).values():
		var problems: PackedStringArray = []
		var team: PackedStringArray = row["team"].split(";", false)
		var enemies := EnemyTeam.parse(row["enemies"], catalog, problems)
		var solution := EnemyTeam.parse(row["solution"], catalog, problems)
		if team.size() != CombatLogValidator.PLAYER_TEAM_SIZE \
				or _ids(solution) != Array(team) or not Array(team).all(catalog.has) \
				or row["team_level"] < 1 or row["enemy_level"] < 1 or row["target_turns"] < 1:
			problems.append("team, solution and levels do not match")
		if not problems.is_empty():
			loader.errors.append("side_challenges %s: %s" % [row["id"], "; ".join(problems)])
			continue
		_challenges.append({"id": row["id"], "seed": _challenges.size(), "team": Array(team), "level": row["team_level"],
				"stars": row["stars"], "enemies": enemies, "enemy_level": row["enemy_level"],
				"solution": solution, "target_turns": row["target_turns"],
				"rewards": {"cloth": row["cloth"], "awakening_shards": row["awakening_shards"]},
				"bonus_mist_thread": row["bonus_mist_thread"],
				"hint_key": "challenge.%s.hint" % row["id"]})


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Challenge:
	var tables := {}
	for table: String in CombatEngine.TABLES + ["side_challenges"] + Friendship.OWN_TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return Challenge.new(loader, tables)


## Challenges in the rotation.
func count() -> int:
	return _challenges.size()


## The challenge of a game day ("YYYY-MM-DD"): {id, seed, team, level, stars, enemies, enemy_level,
## solution, target_turns, rewards, bonus_mist_thread, hint_key}, {} for an invalid day.
func of_day(day: String) -> Dictionary:
	if _challenges.is_empty() or not PlayerState.is_day(day):
		return {}
	var number := int(Time.get_unix_time_from_datetime_string(day)) / DAY_SECONDS
	return _challenges[posmod(number, _challenges.size())].duplicate(true)


## The team before the player moves it: the table's order, front row first.
func default_placement(day: String) -> Array:
	var placement := []
	var team: Array = of_day(day).get("team", [])
	for i in team.size():
		placement.append({"monster_id": team[i], "row": i / CombatLogValidator.COLS,
				"col": i % CombatLogValidator.COLS})
	return placement


## Today's {day, done, best_turns} on `day`; nothing is stored.
func view(state: PlayerState, day: String) -> Dictionary:
	var entry := state.get_side_game(GAME_ID)
	# A clock set back gives no second reward: the stored day stands.
	if entry.is_empty() or day > entry["day"]:
		return {"day": day, "done": false, "best_turns": 0}
	return entry


## The fight of `placement` ([{monster_id, row, col, orders?}], each monster of the day once) on
## the day of `challenge`.
func combat_input(challenge: Dictionary, placement: Array, fight_seed: int) -> Dictionary:
	var player := []
	for spec: Dictionary in placement:
		var unit := {"monster_id": spec.get("monster_id", ""), "row": spec.get("row"),
				"col": spec.get("col"), "level": challenge["level"], "stars": challenge["stars"]}
		if spec.has("orders"):
			unit["orders"] = spec["orders"].duplicate()
		player.append(unit)
	var enemy := []
	for spec: Dictionary in challenge["enemies"]:
		var unit := spec.duplicate()
		unit["level"] = challenge["enemy_level"]
		enemy.append(unit)
	return {"version": 3, "mode": MODE, "seed": fight_seed,
			"teams": {"player": player, "enemy": enemy}}


## {won, turns, input, log, errors} of `placement` against the challenge of `day`; no state.
func simulate(day: String, placement: Array) -> Dictionary:
	var result := {"errors": PackedStringArray(), "won": false, "turns": 0, "input": {}, "log": {}}
	var today := of_day(day)
	if today.is_empty():
		result["errors"].append("no challenge today")
		return result
	var ids := _ids(placement)
	var team: Array = today["team"].duplicate()
	ids.sort()
	team.sort()
	if ids != team:
		result["errors"].append("the team of the day cannot be changed")
		return result
	var input := combat_input(today, placement, today["seed"])
	var combat_log := _engine.simulate(input)
	if combat_log.is_empty():
		result["errors"].append_array(_engine.errors)
		return result
	var end: Dictionary = combat_log["events"][-1]
	result["won"] = end["winner"] == "player"
	result["turns"] = ceili(end["t"])
	result["input"] = input
	result["log"] = combat_log
	return result


## One try on the game day of `now`, retries free. The reward is paid on the first win of the day,
## the bonus on the first win in fewer turns than the target. Returns `simulate` plus {day,
## rewards}; `errors` non-empty means nothing was fought.
func fight(state: PlayerState, placement: Array, now: int) -> Dictionary:
	var day := GameDay.of(now)
	var result := simulate(day, placement)
	result["day"] = day
	result["rewards"] = {}
	# The preset team of the day: only the monsters the player owns grow closer.
	if _friendship and result["errors"].is_empty():
		result["hearts"] = _friendship.after_log(state, result["input"], result["log"], now)
	if not result["errors"].is_empty() or not result["won"]:
		return result
	var entry := view(state, day)
	if entry["day"] != day:
		result["errors"].append("the clock is behind the last win")
		return result
	var today := of_day(day)
	var target: int = today["target_turns"]
	var rewards := {}
	if not entry["done"]:
		for currency: String in REWARD_COLUMNS:
			if today["rewards"][currency] > 0:
				rewards[currency] = today["rewards"][currency]
	var had_bonus: bool = entry["done"] and entry["best_turns"] < target
	if result["turns"] < target and not had_bonus and today["bonus_mist_thread"] > 0:
		rewards[BONUS_CURRENCY] = today["bonus_mist_thread"]
	if not entry["done"] or result["turns"] < entry["best_turns"]:
		entry["best_turns"] = result["turns"]
		entry["done"] = true
		result["errors"] = state.save_side_game(GAME_ID, entry, rewards, [], now)
	if result["errors"].is_empty():
		result["rewards"] = rewards
	return result


static func _ids(units: Array) -> Array:
	return units.map(func(unit: Dictionary) -> String: return str(unit.get("monster_id", "")))
