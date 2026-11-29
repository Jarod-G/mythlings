class_name TeamSearch
extends RefCounted
## Genetic search of the best team against a Titan and an affix (E9-4, GDD §7): monsters, cells and
## pre-combat orders, all monsters at `search_level` with no upgrade, scored by the damage of one
## boss fight. The best teams of a generation survive; the others are bred from tournament winners
## and mutated. Same data, settings and seed give the same result.

const TEAM_SIZE := 5
const COLUMNS: Array[String] = ["titan", "affix", "score", "team"]
## balance.csv ids, by field.
const SETTING_IDS := {
	"population": "search_population",
	"generations": "search_generations",
	"elites": "search_elites",
	"level": "search_level",
}
## The seed of every scored fight: scores only depend on the team.
const FIGHT_SEED := 1

## Settings, read from balance.csv; a caller may change them before `best`.
var population := 0
var generations := 0
var elites := 0
var level := 0
## Why the last `best` stopped.
var errors: PackedStringArray = []

var _engine: CombatEngine
var _boss_rules: BossRules
var _monsters: Array = []
var _titans := {}


## `tables` holds the CombatEngine.TABLES tables. Missing settings go to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	_engine = CombatEngine.new(loader, tables)
	_boss_rules = BossRules.new(loader, tables)
	var balance: Dictionary = tables.get("balance", {})
	_monsters = Array(MonsterCatalog.new(loader, tables.get("monsters", {}),
			tables.get("skills", {}), balance).ids())
	_titans = tables.get("titans", {})
	for field: String in SETTING_IDS:
		var id: String = SETTING_IDS[field]
		if balance.has(id):
			set(field, int(balance[id]["value"]))
		else:
			loader.errors.append("balance: missing value \"%s\"" % id)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> TeamSearch:
	var tables := {}
	for table: String in CombatEngine.TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return TeamSearch.new(loader, tables)


## Every {titan, affix} pair, Titan by Titan.
func combos() -> Array:
	var result := []
	for titan: String in _titans:
		for affix in _boss_rules.affix_ids():
			result.append({"titan": titan, "affix": affix})
	return result


## The C1 input of `team` against the Titan with the affix.
func combat_input(team: Array, titan: String, affix: String) -> Dictionary:
	var player := []
	for unit: Dictionary in team:
		var copy := unit.duplicate(true)
		copy["level"] = level
		player.append(copy)
	return {"version": CombatLogValidator.BOSS_RULES_VERSION, "mode": "boss", "seed": FIGHT_SEED,
			"affix": affix, "teams": {"player": player, "enemy": [{"monster_id": titan,
					"source": "enemies", "level": int(_titans[titan]["level"]), "row": 0, "col": 1}]}}


## Damage of `team`, -1 (with `errors`) when the fight cannot run.
func score(team: Array, titan: String, affix: String) -> int:
	var combat_log := _engine.simulate(combat_input(team, titan, affix))
	if combat_log.is_empty():
		errors.append_array(_engine.errors)
		return -1
	return combat_log["events"][-1]["score"]


## The best {titan, affix, score, team} found with `seed_value`, {} with `errors` on a problem.
func best(titan: String, affix: String, seed_value: int) -> Dictionary:
	errors = PackedStringArray()
	if not _titans.has(titan) or _boss_rules.affix(affix).is_empty():
		errors.append("search: unknown Titan or affix \"%s\" \"%s\"" % [titan, affix])
		return {}
	if population < 2 or elites < 1 or elites >= population or generations < 1 \
			or _monsters.size() <= TEAM_SIZE or level < 1:
		errors.append("search: needs 1 <= elites < population, generations and level >= 1")
		return {}
	var rng := Rng.new(seed_value)
	var teams := []
	for i in population:
		teams.append(_random_team(rng))
	var ranked := []
	for generation in generations:
		ranked = []
		for i in teams.size():
			var damage := score(teams[i], titan, affix)
			if damage < 0:
				return {}
			ranked.append({"score": damage, "order": i, "team": teams[i]})
		ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a["score"] > b["score"] or (a["score"] == b["score"] and a["order"] < b["order"]))
		if generation == generations - 1:
			break
		teams = []
		for i in population:
			if i < elites:
				teams.append(ranked[i]["team"])
			else:
				teams.append(_mutate(_cross(_pick(ranked, rng), _pick(ranked, rng), rng), rng))
	return {"titan": titan, "affix": affix, "score": ranked[0]["score"], "team": ranked[0]["team"]}


## Share of the rows' teams each monster is in, by monster id.
static func usage(rows: Array) -> Dictionary:
	var shares := {}
	for row: Dictionary in rows:
		for unit: Dictionary in row["team"]:
			shares[unit["monster_id"]] = shares.get(unit["monster_id"], 0.0) + 1.0 / rows.size()
	return shares


## One line per row: the team is "id:row:col:target:ultimate" units joined with "|".
static func to_csv(rows: Array) -> String:
	var text := ",".join(COLUMNS) + "\n"
	for row: Dictionary in rows:
		var units: Array = row["team"].map(func(unit: Dictionary) -> String:
			return "%s:%d:%d:%s:%s" % [unit["monster_id"], unit["row"], unit["col"],
					unit["orders"]["target"], unit["orders"]["ultimate"]])
		text += "%s,%s,%d,%s\n" % [row["titan"], row["affix"], row["score"], "|".join(units)]
	return text


func _random_team(rng: Rng) -> Array:
	var ids := _monsters.duplicate()
	rng.shuffle(ids)
	var cells := range(Grid.ROWS * Grid.COLS)
	rng.shuffle(cells)
	var team := []
	for i in TEAM_SIZE:
		team.append(_unit(ids[i], cells[i], _random_orders(rng)))
	return team


static func _unit(id: String, cell: int, orders: Dictionary) -> Dictionary:
	return {"monster_id": id, "row": cell / Grid.COLS, "col": cell % Grid.COLS, "orders": orders}


static func _random_orders(rng: Rng) -> Dictionary:
	return {"target": rng.pick(CombatLogValidator.TARGET_ORDERS),
			"ultimate": rng.pick(CombatLogValidator.ULTIMATE_ORDERS)}


## The winner of two random picks.
static func _pick(ranked: Array, rng: Rng) -> Array:
	var index := mini(rng.int_range(0, ranked.size() - 1), rng.int_range(0, ranked.size() - 1))
	return ranked[index]["team"]


## Five monsters drawn from both parents, each keeping its orders and, when free, its cell.
func _cross(first: Array, second: Array, rng: Rng) -> Array:
	var pool := first + second
	rng.shuffle(pool)
	var team := []
	var ids := {}
	var cells := {}
	for unit: Dictionary in pool:
		if team.size() == TEAM_SIZE or ids.has(unit["monster_id"]):
			continue
		var cell: int = unit["row"] * Grid.COLS + unit["col"]
		while cells.has(cell):
			cell = (cell + 1) % (Grid.ROWS * Grid.COLS)
		ids[unit["monster_id"]] = true
		cells[cell] = true
		team.append(_unit(unit["monster_id"], cell, unit["orders"].duplicate()))
	return team


## One change: another monster, another cell (swapping if taken) or other orders.
func _mutate(team: Array, rng: Rng) -> Array:
	var index := rng.int_range(0, team.size() - 1)
	var unit: Dictionary = team[index]
	match rng.int_range(0, 2):
		0:
			var used := team.map(func(u: Dictionary) -> String: return u["monster_id"])
			unit["monster_id"] = rng.pick(_monsters.filter(
					func(id: String) -> bool: return not id in used))
		1:
			var cell := rng.int_range(0, Grid.ROWS * Grid.COLS - 1)
			for other: Dictionary in team:
				if other["row"] * Grid.COLS + other["col"] == cell:
					other["row"] = unit["row"]
					other["col"] = unit["col"]
			unit["row"] = cell / Grid.COLS
			unit["col"] = cell % Grid.COLS
		2:
			unit["orders"] = _random_orders(rng)
	return team
