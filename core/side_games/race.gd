class_name Race
extends RefCounted
## "La Course des Mythlings" (E17-13, #665): once a game day, one owned monster races five rivals,
## the same for everyone. A runner's score is its base speed plus the bonus of the day's course for
## its element and role, so the outcome can be computed before entering. The gold bet pays at fixed
## odds by placing. Values come from `side_race.csv`, courses from `side_race_courses.csv`, progress
## lives in PlayerState (C3 §7).

# Day numbers and payouts are whole: integer divisions are meant.
@warning_ignore_start("integer_division")

const GAME_ID := "race"
const DAY_SECONDS := 86400
const CURRENCY := "gold"
const PARAMETERS: Array[String] = ["bet_cap", "rivals", "odds_first", "odds_second", "odds_third"]
## Payout parameters by placing, first first; a later placing pays nothing.
const ODDS: Array[String] = ["odds_first", "odds_second", "odds_third"]

var _catalog: MonsterCatalog
var _values := {}
var _courses: Array[Dictionary] = []


## `values` and `courses` are the DataLoader "side_race" and "side_race_courses" tables.
func _init(loader: DataLoader, catalog: MonsterCatalog, values: Dictionary,
		courses: Dictionary) -> void:
	_catalog = catalog
	for id in PARAMETERS:
		if not values.has(id):
			loader.errors.append("side_race: missing value \"%s\"" % id)
		_values[id] = int(values.get(id, {}).get("value", 0))
	for row: Dictionary in courses.values():
		if not row["element"] in MonsterDef.ELEMENTS or not row["role"] in MonsterDef.ROLES:
			loader.errors.append("side_race_courses: invalid course \"%s\"" % row["id"])
			continue
		var course := row.duplicate()
		course["name_key"] = "race.%s.name" % row["id"]
		_courses.append(course)
	if _courses.is_empty() or _values["rivals"] >= catalog.ids().size():
		loader.errors.append("side_race: no course or too many rivals")


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Race:
	return Race.new(loader, MonsterCatalog.load_from(loader, data_dir),
			loader.load_table("side_race", data_dir),
			loader.load_table("side_race_courses", data_dir))


func bet_cap() -> int:
	return _values["bet_cap"]


## The race of a game day ("YYYY-MM-DD"): {course: {id, element, element_bonus, role, role_bonus,
## name_key}, rivals: [{monster_id, score}]}, {} for an invalid day.
func of_day(day: String) -> Dictionary:
	if _courses.is_empty() or not PlayerState.is_day(day):
		return {}
	var rng := Rng.new(int(Time.get_unix_time_from_datetime_string(day)) / DAY_SECONDS)
	var course: Dictionary = rng.pick(_courses)
	var field := Array(_catalog.ids())
	rng.shuffle(field)
	var rivals := []
	for id: String in field.slice(0, _values["rivals"]):
		rivals.append({"monster_id": id, "score": _score(id, course)})
	return {"course": course.duplicate(), "rivals": rivals}


## The score of `monster_id` on the course of `day`, 0 for an unknown monster.
func score_of(monster_id: String, day: String) -> int:
	var today := of_day(day)
	if today.is_empty() or not _catalog.has(monster_id):
		return 0
	return _score(monster_id, today["course"])


## Where `monster_id` would finish on `day`, 1 first; a tie goes to the player. 0 if it cannot run.
func placing_of(monster_id: String, day: String) -> int:
	var score := score_of(monster_id, day)
	if score == 0:
		return 0
	return 1 + of_day(day)["rivals"].filter(
			func(rival: Dictionary) -> bool: return rival["score"] > score).size()


## Gold paid back for `bet` at `placing`, rounded down.
func payout(bet: int, placing: int) -> int:
	if placing < 1 or placing > ODDS.size():
		return 0
	return bet * _values[ODDS[placing - 1]] / 100


## Today's {day, entry ({monster_id, bet} or null), placing (0 before)}; nothing is stored.
func view(state: PlayerState, day: String) -> Dictionary:
	var stored := state.get_side_game(GAME_ID)
	# A clock set back gives no second race: the stored day stands.
	if stored.is_empty() or day > stored["day"]:
		return {"day": day, "entry": null, "placing": 0}
	return stored


## Races `monster_id` with `bet` gold (0 to the cap) on the game day of `now`. Returns {errors,
## placing, payout}; `errors` non-empty means nothing changed.
func enter(state: PlayerState, monster_id: String, bet: int, now: int) -> Dictionary:
	var entry := view(state, GameDay.of(now))
	var result := {"errors": PackedStringArray(), "placing": 0, "payout": 0}
	if entry["entry"] != null:
		result["errors"].append("already raced today")
	if not state.owns(monster_id) or not _catalog.has(monster_id):
		result["errors"].append("monster \"%s\" is not owned" % monster_id)
	if bet < 0 or bet > bet_cap():
		result["errors"].append("a bet goes from 0 to %d" % bet_cap())
	elif bet > state.get_currency(CURRENCY):
		result["errors"].append("not enough gold")
	if not result["errors"].is_empty():
		return result
	var placing := placing_of(monster_id, entry["day"])
	var won := payout(bet, placing)
	entry["entry"] = {"monster_id": monster_id, "bet": bet}
	entry["placing"] = placing
	state.batch(func() -> void:
		var rewards := {CURRENCY: won} if won > 0 else {}
		result["errors"] = state.save_side_game(GAME_ID, entry, rewards, [], now)
		if result["errors"].is_empty() and bet > 0:
			state.spend_currency(CURRENCY, bet, now))
	if result["errors"].is_empty():
		result["placing"] = placing
		result["payout"] = won
	return result


func _score(monster_id: String, course: Dictionary) -> int:
	var definition := _catalog.get_def(monster_id)
	var score := definition.spd
	if definition.element == course["element"]:
		score += course["element_bonus"]
	if definition.role == course["role"]:
		score += course["role_bonus"]
	return score
