class_name BalanceReport
extends RefCounted
## The automatic balance report (E9-2, GDD §7). Every monster fights at the same level, with no
## star, relic or talent.
##
## - Win rate and impact: `matchups` pairs of random teams, each played from both sides. A fight that
##   reaches the time limit counts half a win for each team. `impact` is the win rate of the teams
##   with the monster minus that of the teams without it.
## - Boss damage: `boss_runs` random teams against every boss of `enemies.csv`; the average HP +
##   shield a monster removes from the boss per fight.
## - A monster is an outlier when its win rate leaves [`win_rate_min`, `win_rate_max`].
##
## Teams are 5 different monsters; the 3 most front-line roles take the front row, in random columns.
## Everything random comes from one seeded Rng: same data and seed → same report.

const BALANCE_IDS := {
	"matchups": "report_matchups",
	"boss_runs": "report_boss_runs",
	"level": "report_level",
	"win_rate_min": "report_win_rate_min",
	"win_rate_max": "report_win_rate_max",
}
## From the front of the team to its back (GDD §4).
const ROLE_ORDER: Array[String] = ["guardian", "blade", "stalker", "binder", "arcanist", "support"]
const TEAM_SIZE := 5
const COLUMNS: Array[String] = ["monster_id", "games", "win_rate", "impact", "boss_damage", "outlier"]

## Settings, read from balance.csv; a caller may change them before `run`.
var matchups := 0
var boss_runs := 0
var level := 0
var win_rate_min := 0.0
var win_rate_max := 0.0
## Why the last `run` stopped.
var errors: PackedStringArray = []

var _engine: CombatEngine
var _catalog: MonsterCatalog
var _bosses: PackedStringArray = []


## `tables` holds the CombatEngine.TABLES tables. Missing settings go to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	_engine = CombatEngine.new(loader, tables)
	var balance: Dictionary = tables.get("balance", {})
	_catalog = MonsterCatalog.new(loader, tables.get("monsters", {}), tables.get("skills", {}), balance)
	for id: String in tables.get("enemies", {}):
		if tables["enemies"][id]["is_boss"]:
			_bosses.append(id)
	for field: String in BALANCE_IDS:
		var id: String = BALANCE_IDS[field]
		if not balance.has(id):
			loader.errors.append("balance: missing value \"%s\"" % id)
		elif get(field) is int:
			set(field, int(balance[id]["value"]))
		else:
			set(field, float(balance[id]["value"]))


## One row per monster, in id order, with the COLUMNS keys. Empty, with `errors`, when a fight
## cannot run.
func run(seed: int) -> Array:
	errors = PackedStringArray()
	var ids := Array(_catalog.ids())
	if ids.size() < TEAM_SIZE or level < 1:
		errors.append("report: needs at least %d monsters and a level >= 1" % TEAM_SIZE)
		return []
	var rng := Rng.new(seed)
	var tally := {}
	for id: String in ids:
		tally[id] = {"games": 0, "wins": 0.0, "boss_fights": 0, "boss_damage": 0}
	var total_games := 0
	var total_wins := 0.0
	for i in matchups:
		var first := _random_team(ids, rng)
		var second := _random_team(ids, rng)
		for sides: Array in [[first, second], [second, first]]:
			var combat_log := _fight("tower", sides[0], sides[1], rng)
			if combat_log.is_empty():
				return []
			var end: Dictionary = combat_log["events"][-1]
			for side in 2:
				var won := 0.5
				if end["reason"] != "time_limit":
					won = 1.0 if end["winner"] == CombatLogValidator.SIDES[side] else 0.0
				for unit: Dictionary in sides[side]:
					tally[unit["monster_id"]]["games"] += 1
					tally[unit["monster_id"]]["wins"] += won
				total_games += 1
				total_wins += won
	if not _bosses.is_empty() and not _run_bosses(ids, rng, tally):
		return []
	var rows: Array = []
	for id: String in ids:
		var seen: Dictionary = tally[id]
		var games: int = seen["games"]
		var rate: float = seen["wins"] / games if games > 0 else 0.0
		var others := total_games - games
		var without: float = (total_wins - seen["wins"]) / others if others > 0 else 0.0
		rows.append({
			"monster_id": id, "games": games, "win_rate": rate,
			"impact": rate - without if games > 0 and others > 0 else 0.0,
			"boss_damage": float(seen["boss_damage"]) / maxi(1, seen["boss_fights"]),
			"outlier": games > 0 and is_outlier(rate),
		})
	return rows


func is_outlier(win_rate: float) -> bool:
	return win_rate < win_rate_min or win_rate > win_rate_max


## Ids of the rows outside the win rate range.
func outliers(rows: Array) -> PackedStringArray:
	var result := PackedStringArray()
	for row: Dictionary in rows:
		if row["outlier"]:
			result.append(row["monster_id"])
	return result


func to_csv(rows: Array) -> String:
	var text := ",".join(PackedStringArray(COLUMNS)) + "\n"
	for row: Dictionary in rows:
		text += "%s,%d,%.4f,%.4f,%.1f,%s\n" % [row["monster_id"], row["games"], row["win_rate"],
				row["impact"], row["boss_damage"], row["outlier"]]
	return text


func _run_bosses(ids: Array, rng: Rng, tally: Dictionary) -> bool:
	for i in boss_runs:
		var team := _random_team(ids, rng)
		for boss in _bosses:
			var enemy := [{"monster_id": boss, "source": "enemies", "level": 1, "row": 0, "col": 1}]
			var combat_log := _fight("boss", team, enemy, rng)
			if combat_log.is_empty():
				return false
			for unit: Dictionary in team:
				tally[unit["monster_id"]]["boss_fights"] += 1
			_count_damage(combat_log["events"], team, tally)
	return true


## Adds the HP + shield each player unit removed from the enemy side (no overkill).
func _count_damage(events: Array, team: Array, tally: Dictionary) -> void:
	var hp := {}
	for event: Dictionary in events:
		match event["type"]:
			"spawn":
				hp[event["actor"]["uid"]] = event["hp"]
			"heal":
				hp[event["targets"][0]["uid"]] = event["hp"]
			"damage":
				var target: Dictionary = event["targets"][0]
				var removed: int = event["absorbed"] + hp[target["uid"]] - event["hp"]
				hp[target["uid"]] = event["hp"]
				var actor: Variant = event["actor"]
				if target["side"] == "enemy" and actor != null and actor["side"] == "player":
					var index := int((actor["uid"] as String).substr(1))
					tally[team[index]["monster_id"]]["boss_damage"] += removed


## `team` units are C1 units; the fight's seed is drawn from `rng`.
func _fight(mode: String, team: Array, enemy: Array, rng: Rng) -> Dictionary:
	var combat_log := _engine.simulate({"version": 1, "mode": mode, "seed": rng.int_range(0, 1 << 30),
			"teams": {"player": team, "enemy": enemy}})
	if combat_log.is_empty():
		errors.append_array(_engine.errors)
	return combat_log


func _random_team(ids: Array, rng: Rng) -> Array:
	var pool := ids.duplicate()
	rng.shuffle(pool)
	var chosen := pool.slice(0, TEAM_SIZE)
	# The shuffled order breaks ties between monsters of the same role.
	var ranked: Array = []
	for role in ROLE_ORDER:
		for id: String in chosen:
			if _catalog.get_def(id).role == role:
				ranked.append(id)
	var front := range(Grid.COLS)
	var back := range(Grid.COLS)
	rng.shuffle(front)
	rng.shuffle(back)
	var team: Array = []
	for i in ranked.size():
		var row := Grid.FRONT if i < Grid.COLS else Grid.BACK
		var col: int = front[i] if row == Grid.FRONT else back[i - Grid.COLS]
		team.append({"monster_id": ranked[i], "level": level, "row": row, "col": col})
	return team
