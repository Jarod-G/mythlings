class_name Titan
extends RefCounted
## The Titan of the week (E6-7, GDD §2): one boss per ISO week of the game day, in the
## order of `titans.csv`, open after the campaign chapter of `mode_unlocks` "titan". Attempts come
## each day and stack; each is scored by the damage dealt until the time limit, and the best one of
## the week is kept. The seed is the week, so a team scores the same for every player.
##
## Balanced mode has its own attempts and leaderboard, and every monster fights at one level with
## no stars or relics. Damage tiers (`titan_tiers.csv`) are paid as soon as an attempt reaches
## them; the rank rewards (`titan_ranks.csv`) once the week is over, from the server rank.

## DataLoader tables the Titan needs on top of the campaign's.
# Day and week numbers are whole: integer divisions are meant.
@warning_ignore_start("integer_division")

const OWN_TABLES: Array[String] = ["titans", "mode_unlocks", "titan_tiers", "titan_ranks"]
const MODE := "titan"
const SCORE_MODE := "titan_free"
const BALANCED_MODE := "balanced"
const BALANCED_SCORE_MODE := "titan_balanced"
const BALANCED_LEVEL_ID := "titan_balanced_level"
## A rank reward may exceed the top 1 % one by this share at most (GDD §2).
const RANK_CAP_ID := "titan_rank_reward_cap"
const DAILY_ID := "titan_daily_attempts"
const STOCK_ID := "titan_attempt_stock_max"
## The boss stands in the middle of the front row.
const BOSS_CELL := Vector2i(1, 0)
const DAY_SECONDS := 86400

var _engine: CombatEngine
var _campaign: Campaign
var _power: TeamPower
var _unlocks: UnlockRules
var _boss_rules: BossRules
var _dailies: Dailies
var _tiers: Array = []  # rows, damage rising
var _ranks: Array = []  # rows, best first
var _balanced_level := 0
var _titans: Array[Dictionary] = []
var _daily := 0
var _stock_max := 0


## `tables` holds the tables of CombatEngine.TABLES, Campaign.OWN_TABLES and OWN_TABLES. Invalid
## Titans are skipped; every problem goes to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	_engine = CombatEngine.new(loader, tables)
	_campaign = Campaign.new(loader, tables)
	_power = TeamPower.new(loader, tables)
	_unlocks = UnlockRules.new(loader, tables.get("mode_unlocks", {}))
	_boss_rules = BossRules.new(loader, tables)
	_dailies = Dailies.new(loader, tables)
	_load_rewards(loader, tables)
	var economy: Dictionary = tables.get("economy", {})
	for id: String in [DAILY_ID, STOCK_ID]:
		if not economy.has(id):
			loader.errors.append("economy: missing value \"%s\"" % id)
	_daily = int(economy.get(DAILY_ID, {}).get("value", 0))
	_stock_max = int(economy.get(STOCK_ID, {}).get("value", 0))
	var enemies: Dictionary = tables.get("enemies", {})
	for row: Dictionary in tables.get("titans", {}).values():
		if not enemies.get(row["id"], {}).get("is_boss", false) or row["level"] < 1:
			loader.errors.append("titans: invalid Titan \"%s\"" % row["id"])
			continue
		_titans.append({"boss_id": row["id"], "level": row["level"]})


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Titan:
	var tables := {}
	for table: String in CombatEngine.TABLES + Campaign.OWN_TABLES + OWN_TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return Titan.new(loader, tables)


## The ISO week "YYYY-Www" of a game day: the week belongs to the year of its Thursday.
static func week_of(day: String) -> String:
	var number := _day_number(day)
	var thursday := number - posmod(number + 3, 7) + 3
	var year := Time.get_date_string_from_unix_time(thursday * DAY_SECONDS).left(4)
	var week := (thursday - _day_number(year + "-01-01")) / 7 + 1
	return "%s-W%02d" % [year, week]


## The Titan of the week of a game day: {boss_id, level, affix}, {} for an invalid day. The affix
## shifts by one at each full round of Titans, so every pair comes up.
func of_day(day: String) -> Dictionary:
	if _titans.is_empty() or not PlayerState.is_day(day):
		return {}
	# 1970-01-01 was a Thursday: day + 3 counts the weeks from a Monday.
	var week := (_day_number(day) + 3) / 7
	var boss := _titans[posmod(week, _titans.size())].duplicate()
	var affixes := _boss_rules.affix_ids()
	if not affixes.is_empty():
		var shift := week / _titans.size() + posmod(week, _titans.size())
		boss["affix"] = affixes[posmod(shift, affixes.size())]
	return boss


func is_open(state: PlayerState, balanced := false) -> bool:
	var chapters := _campaign.chapters_done(state)
	var rank := state.get_storyteller_rank()
	return _unlocks.is_unlocked(MODE, rank, chapters) \
			and (not balanced or _unlocks.is_unlocked(BALANCED_MODE, rank, chapters))


## The most attempts that can be stacked.
func attempt_limit() -> int:
	return _stock_max


## Attempts available on the game day `day`: the daily ones, added to the unused ones up to the
## stock limit. 0 for a day before the last attempt.
func attempts_left(state: PlayerState, day: String, balanced := false) -> int:
	var titan := state.get_titan(balanced)
	if titan["stock_day"] == "":
		return mini(_daily, _stock_max)
	var days := _day_number(day) - _day_number(titan["stock_day"])
	if days < 0:
		return 0
	return mini(titan["stock"] + days * _daily, _stock_max)


## One attempt with `team` (C3 team format, owned monsters) on the game day of `now`. Returns
## {errors, week, input, log, score, scales, mist_shards (tiers paid), submission (contract C4 §3)};
## `errors` non-empty means nothing
## was fought and `state` is unchanged.
func fight(state: PlayerState, team: Array, now: int, balanced := false) -> Dictionary:
	var day := GameDay.of(now)
	var boss := of_day(day)
	var result := {"errors": PackedStringArray(), "week": week_of(day), "input": {}, "log": {},
			"score": 0, "scales": 0, "mist_shards": 0, "submission": {}}
	if boss.is_empty():
		result["errors"].append("no Titan this week")
		return result
	if not is_open(state, balanced):
		result["errors"].append("the Titan opens after chapter %d"
				% _unlocks.required_chapter(BALANCED_MODE if balanced else MODE))
	var left := attempts_left(state, day, balanced)
	if left <= 0:
		result["errors"].append("no attempt left")
	for unit: Dictionary in team:
		if not state.owns(unit.get("monster_id", "")):
			result["errors"].append("monster \"%s\" is not owned" % unit.get("monster_id", ""))
	if not result["errors"].is_empty():
		return result
	var input := _combat_input(state, team, boss, (_day_number(day) + 3) / 7, balanced)
	var combat_log := _engine.simulate(input)
	if combat_log.is_empty():
		result["errors"].append_array(_engine.errors)
		return result
	var score: int = combat_log["events"][-1]["score"]
	var power := _power.of_units(input["teams"]["player"])
	state.batch(func() -> void:
		state.record_titan_attempt(result["week"], day, score, left - 1, now, balanced)
		_pay_tiers(state, result, balanced, now)
		_dailies.record_fight(state, input, combat_log, now))
	result["input"] = input
	result["log"] = combat_log
	result["score"] = score
	result["submission"] = {"mode": BALANCED_SCORE_MODE if balanced else SCORE_MODE,
			"period": result["week"], "score": score,
			"team": input["teams"]["player"].duplicate(true), "team_power": power,
			"attempts": state.get_titan(balanced)["attempts"], "seed": input["seed"]}
	return result


func _combat_input(state: PlayerState, team: Array, boss: Dictionary, fight_seed: int,
		balanced: bool) -> Dictionary:
	var player := []
	for spec: Dictionary in team:
		var unit := spec.duplicate(true)
		var owned := state.get_monster(unit["monster_id"])
		for key: String in ["level", "stars", "relics", "talents"]:
			unit[key] = owned[key]
		if balanced:
			unit.merge({"level": _balanced_level, "stars": 0, "relics": [null, null]}, true)
		player.append(unit)
	var enemy := {"monster_id": boss["boss_id"], "source": "enemies", "level": boss["level"],
			"row": BOSS_CELL.y, "col": BOSS_CELL.x}
	var input := {"version": CombatLogValidator.BOSS_RULES_VERSION, "mode": "boss", "seed": fight_seed,
			"teams": {"player": player, "enemy": [enemy]}}
	if boss.has("affix"):
		input["affix"] = boss["affix"]
	return input


## The damage tiers, rising: [{id, damage, scales, mist_shards}].
func tiers() -> Array:
	return _tiers.duplicate(true)


## The rank rewards, best first: [{id, max_rank (0 = by percent), percent, scales, mist_shards}].
func rank_rewards() -> Array:
	return _ranks.duplicate(true)


## The best reward of a final `rank` out of `total` players, {} outside every bracket.
func rank_reward(rank: int, total: int) -> Dictionary:
	if rank < 1 or rank > total:
		return {}
	for row: Dictionary in _ranks:
		var within: bool = rank <= row["max_rank"] if row["max_rank"] > 0 \
				else rank * 100.0 <= total * row["percent"]
		if within:
			return row.duplicate()
	return {}


## Pays the rank reward of the finished ISO week `week`, with the server's `rank` and `total` of
## that mode. Returns the reasons it was refused; empty on success. Weeks are claimed in order.
func claim_rank(state: PlayerState, week: String, rank: int, total: int, now: int,
		balanced := false) -> PackedStringArray:
	var reward := rank_reward(rank, total)
	if reward.is_empty():
		return PackedStringArray(["rank %d of %d has no reward" % [rank, total]])
	if week >= week_of(GameDay.of(now)):
		return PackedStringArray(["week %s is not over" % week])
	if not state.claim_titan_rank(week, reward["scales"], reward["mist_shards"], now, balanced):
		return PackedStringArray(["week %s cannot be claimed" % week])
	return PackedStringArray()


## Pays the tiers the best score of the week newly reaches, and writes them in `result`.
func _pay_tiers(state: PlayerState, result: Dictionary, balanced: bool, now: int) -> void:
	var progress := state.get_titan(balanced)
	var reached: int = progress["tier"]
	while reached < _tiers.size() and progress["best"] >= _tiers[reached]["damage"]:
		result["scales"] += _tiers[reached]["scales"]
		result["mist_shards"] += _tiers[reached]["mist_shards"]
		reached += 1
	state.claim_titan_tiers(reached, result["scales"], result["mist_shards"], now, balanced)


## Reads the reward tables and the Balanced level; invalid rows go to `loader.errors`.
func _load_rewards(loader: DataLoader, tables: Dictionary) -> void:
	var balance: Dictionary = tables.get("balance", {})
	_balanced_level = int(balance.get(BALANCED_LEVEL_ID, {}).get("value", 0))
	if _balanced_level < PlayerState.LEVEL_MIN or _balanced_level > PlayerState.LEVEL_MAX:
		loader.errors.append("balance: invalid value \"%s\"" % BALANCED_LEVEL_ID)
	var damage := 0
	for row: Dictionary in tables.get("titan_tiers", {}).values():
		if row["damage"] <= damage or row["scales"] < 0 or row["mist_shards"] < 0:
			loader.errors.append("titan_tiers: invalid tier \"%s\"" % row["id"])
			break
		damage = row["damage"]
		_tiers.append(row)
	var rows: Array = tables.get("titan_ranks", {}).values()
	var top := rows.filter(func(r: Dictionary) -> bool: return r["percent"] == 1.0)
	var cap: float = 1.0 + balance.get(RANK_CAP_ID, {}).get("value", 0.0)
	for row: Dictionary in rows:
		var valid: bool = (row["max_rank"] > 0) != (row["percent"] > 0.0) and not top.is_empty()
		for key: String in ["scales", "mist_shards"]:
			valid = valid and row[key] >= 0 and row[key] <= top[0][key] * cap + 0.001
		if not valid:
			loader.errors.append("titan_ranks: invalid reward \"%s\"" % row["id"])
			continue
		_ranks.append(row)


## Days since 1970-01-01 of a game day.
static func _day_number(day: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(day)) / DAY_SECONDS
