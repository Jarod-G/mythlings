class_name Arena
extends RefCounted
## The Arena (E6-41, C5): grades, what a fight is worth, the defense to upload and the fight against
## an offered defense. The server owns the rating and the day's attempts; this is what the game
## shows of them and fights with. A fight's reward is the server's answer.

const OWN_TABLES: Array[String] = ["arena", "arena_grades", "friendship"]
## The currency of every Arena reward (Éclats de Brume).
const CURRENCY := "mist_shards"
const TEAM_SIZE := 5
const MODE := "tower"
const UNIT_KEYS: Array[String] = ["level", "stars", "relics", "talents"]

var _engine: CombatEngine
var _power: TeamPower
var _dailies: Dailies
var _friendship: Friendship  # null without its table
var _grades: Array[Dictionary] = []  # rows, rising
var _values := {}  # id -> int


## `tables` holds the tables of CombatEngine.TABLES, Dailies.OWN_TABLES and OWN_TABLES.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	_engine = CombatEngine.new(loader, tables)
	_power = TeamPower.new(loader, tables)
	_dailies = Dailies.new(loader, tables)
	if tables.has("friendship"):
		_friendship = Friendship.new(loader, tables)
	for id: String in ["start_rating", "elo_k", "fights_per_day"]:
		if not tables.get("arena", {}).has(id):
			loader.errors.append("arena: missing value \"%s\"" % id)
		_values[id] = int(tables.get("arena", {}).get(id, {}).get("value", 0))
	for row: Dictionary in tables.get("arena_grades", {}).values():
		_grades.append(row.duplicate())
	_grades.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["min_rating"] < b["min_rating"])
	if _grades.is_empty() or _grades[0]["min_rating"] != 0:
		loader.errors.append("arena_grades: a grade must start at 0")


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Arena:
	var tables := {}
	for table: String in CombatEngine.TABLES + Dailies.OWN_TABLES + OWN_TABLES:
		if not tables.has(table):
			tables[table] = loader.load_table(table, data_dir)
	return Arena.new(loader, tables)


func start_rating() -> int:
	return _values["start_rating"]


func fights_per_day() -> int:
	return _values["fights_per_day"]


## The grades, rising: [{id, min_rating, reset_rating, season_reward}].
func grades() -> Array[Dictionary]:
	return _grades.duplicate(true)


func grade_of(rating: int) -> String:
	var id := ""
	for row: Dictionary in _grades:
		if rating >= row["min_rating"]:
			id = row["id"]
	return id


## The grade after the one of `rating` ({id, min_rating, …}), {} at the top.
func next_grade(rating: int) -> Dictionary:
	for row: Dictionary in _grades:
		if rating < row["min_rating"]:
			return row.duplicate()
	return {}


## Days of the season left at `now`, today included: the season is the Paris calendar month.
static func days_left(now: int) -> int:
	var day := GameDay.of(now + GameDay.RESET_SECONDS)
	var year := int(day.left(4))
	var month := int(day.substr(5, 2))
	var next := Time.get_unix_time_from_datetime_string("%04d-%02d-01T00:00:00"
			% [year + month / 12, month % 12 + 1])
	var last := int(Time.get_date_string_from_unix_time(next - 1).right(2))
	return last - int(day.right(2)) + 1


## Éclats de Brume of a season ended in `grade`, 0 for an unknown one.
func season_reward(grade: String) -> int:
	for row: Dictionary in _grades:
		if row["id"] == grade:
			return row["season_reward"]
	return 0


## The rating change the server will apply: {win, loss} (Elo, C5 §2).
func preview(rating: int, their_rating: int) -> Dictionary:
	var expected := 1.0 / (1.0 + pow(10.0, (their_rating - rating) / 400.0))
	return {"win": roundi(_values["elo_k"] * (1.0 - expected)),
			"loss": roundi(_values["elo_k"] * -expected)}


## C1 units of the owned monsters of `team` (C3 team format), as they are now.
func units_of(state: PlayerState, team: Array) -> Array:
	var units := []
	for spec: Dictionary in team:
		if not state.owns(spec.get("monster_id", "")):
			continue
		var unit := spec.duplicate(true)
		var owned := state.get_monster(unit["monster_id"])
		for key: String in UNIT_KEYS:
			unit[key] = owned[key]
		units.append(unit)
	return units


## What `arena_defense_set` sends for the Arena defense of `state`: {defense, storyteller,
## team_power (without the gear)}, {} while the defense is not 5 owned monsters.
func defense_upload(state: PlayerState) -> Dictionary:
	var units := units_of(state, state.get_arena_defense())
	if units.size() != TEAM_SIZE:
		return {}
	return {"defense": units, "storyteller": state.get_storyteller_bonus(),
			"team_power": _power.of_units(units)}


## Fights the defense of `offer` ({defense, storyteller}, from the server) with `team` and the
## server's `fight_seed`. Returns {errors, input, log, won, digest, team, storyteller}; `errors`
## non-empty means nothing was fought. Counts for the daily quests.
func fight(state: PlayerState, team: Array, offer: Dictionary, fight_seed: int,
		now: int) -> Dictionary:
	var result := {"errors": PackedStringArray(), "input": {}, "log": {}, "won": false,
			"digest": "", "team": units_of(state, team),
			"storyteller": state.get_storyteller_bonus()}
	var defense: Variant = whole(offer.get("defense"))
	if result["team"].size() != TEAM_SIZE:
		result["errors"].append("the team needs %d owned monsters" % TEAM_SIZE)
	if not defense is Array or defense.any(func(u: Variant) -> bool: return not u is Dictionary):
		result["errors"].append("no defense to fight")
	if not result["errors"].is_empty():
		return result
	var input := {"version": CombatLogValidator.DUO_VERSION, "mode": MODE,
			"seed": fight_seed,
			"teams": {"player": result["team"].duplicate(true), "enemy": defense}}
	var bonuses := {}
	var theirs: Variant = whole(offer.get("storyteller"))
	if not result["storyteller"].is_empty():
		bonuses["player"] = result["storyteller"]
	if theirs is Dictionary and not theirs.is_empty():
		bonuses["enemy"] = theirs
	if not bonuses.is_empty():
		input["storyteller"] = bonuses
	var combat_log := _engine.simulate(input)
	if combat_log.is_empty():
		result["errors"].append_array(_engine.errors)
		return result
	result["input"] = input
	result["log"] = combat_log
	result["won"] = combat_log["events"][-1]["winner"] == "player"
	result["digest"] = JSON.stringify(combat_log).sha256_text()
	state.record_duos(HiddenLinks.seen_in(combat_log), now)
	_dailies.record_fight(state, input, combat_log, now)
	if _friendship:
		result["hearts"] = _friendship.after_log(state, input, combat_log, now)
	return result


## Credits the reward the server gave for a fight or a season.
func pay(state: PlayerState, reward: int, now: int) -> void:
	if reward > 0:
		state.add_currency(CURRENCY, reward, now)


## `value` with the whole floats of JSON turned back into the integers of C1.
static func whole(value: Variant) -> Variant:
	if value is float and value == floorf(value):
		return int(value)
	if value is Array:
		return value.map(whole)
	if value is Dictionary:
		var copy := {}
		for key: Variant in value:
			copy[key] = whole(value[key])
		return copy
	return value
