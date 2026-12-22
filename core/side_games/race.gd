class_name Race
extends RefCounted
## "La Course des Mythlings" (E17-13, #665): once a game day, one owned monster races five rivals,
## the same for everyone. A runner's score is its base speed plus the bonus of the day's course for
## its element and role. At the race each runner adds a random luck bonus, fixed by the day and the
## monster: only the chances of a placing show before entering. The gold bet pays at fixed odds by
## placing. Values come from `side_race.csv`, courses from `side_race_courses.csv`, progress
## lives in PlayerState (C3 §7).

# Day numbers and payouts are whole: integer divisions are meant.
@warning_ignore_start("integer_division")

const GAME_ID := "race"
const DAY_SECONDS := 86400
const CURRENCY := "gold"
const PARAMETERS: Array[String] = ["bet_cap", "rivals", "luck_cap", "odds_first", "odds_second", "odds_third"]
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


## Where `monster_id` finishes on `day`, luck included, 1 first. 0 if it cannot run. Never shown
## before the entry: `chances_of` is.
func placing_of(monster_id: String, day: String) -> int:
	var order := finishing_order(monster_id, day)
	for at in order.size():
		if order[at]["mine"]:
			return at + 1
	return 0


## The arrival of the race of `monster_id` on `day`: the six runners, first first, as {monster_id,
## score, mine}; [] if it cannot run. A tie goes to the player. `placing` (a race already run) puts
## the player there, the rivals keeping their order.
func finishing_order(monster_id: String, day: String, placing := 0) -> Array:
	var score := score_of(monster_id, day)
	if score == 0:
		return []
	var order := []
	var finals := []
	for rival: Dictionary in of_day(day)["rivals"]:
		var final: int = rival["score"] + _luck(day, "rival", rival["monster_id"])
		var at := 0
		while at < finals.size() and finals[at] >= final:
			at += 1
		finals.insert(at, final)
		order.insert(at, {"monster_id": rival["monster_id"], "score": rival["score"], "mine": false})
	if placing < 1:
		var mine := score + _luck(day, "entry", monster_id)
		placing = 1 + finals.filter(func(final: int) -> bool: return final > mine).size()
	order.insert(placing - 1, {"monster_id": monster_id, "score": score, "mine": true})
	return order


## The chances of `monster_id` to finish 1st, 2nd and 3rd on `day`, from 0 to 1, [] if it cannot
## run. Computed over every possible luck, so they say nothing of the race's own draw.
func chances_of(monster_id: String, day: String) -> Array[float]:
	var score := score_of(monster_id, day)
	var chances: Array[float] = []
	if score == 0:
		return chances
	var cap: int = _values["luck_cap"]
	var rivals: Array = of_day(day)["rivals"]
	chances.resize(ODDS.size())
	chances.fill(0.0)
	for luck in cap + 1:
		var ahead: Array[float] = [1.0]  # ahead[n]: chance that n rivals beat this luck
		for rival: Dictionary in rivals:
			var beats := clampi(rival["score"] + cap - score - luck, 0, cap + 1) / float(cap + 1)
			ahead.append(0.0)
			for n in range(ahead.size() - 1, 0, -1):
				ahead[n] = ahead[n] * (1.0 - beats) + ahead[n - 1] * beats
			ahead[0] *= 1.0 - beats
		for n in mini(ODDS.size(), ahead.size()):
			chances[n] += ahead[n] / (cap + 1)
	return chances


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


func _luck(day: String, salt: String, monster_id: String) -> int:
	return Rng.new(hash("race|%s|%s|%s" % [day, salt, monster_id])).int_range(0, _values["luck_cap"])


func _score(monster_id: String, course: Dictionary) -> int:
	var definition := _catalog.get_def(monster_id)
	var score := definition.spd
	if definition.element == course["element"]:
		score += course["element_bonus"]
	if definition.role == course["role"]:
		score += course["role_bonus"]
	return score
