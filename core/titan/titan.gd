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
##
## Legend fatigue (E6-8): a top 100 rank rests the team's top damage dealers for the next week, in
## both modes, and the first top 100 entry multiplies that reward's Mist Shards.

## DataLoader tables the Titan needs on top of the campaign's.
# Day and week numbers are whole: integer divisions are meant.
@warning_ignore_start("integer_division")

const OWN_TABLES: Array[String] = ["titans", "mode_unlocks", "titan_tiers", "titan_ranks",
		"friendship"]
const MODE := "titan"
const SCORE_MODE := "titan_free"
const BALANCED_MODE := "balanced"
const BALANCED_SCORE_MODE := "titan_balanced"
const BALANCED_LEVEL_ID := "titan_balanced_level"
## A rank reward may exceed the top 1 % one by this share at most (GDD §2).
const RANK_CAP_ID := "titan_rank_reward_cap"
const EXHAUSTED_ID := "titan_fatigue_monsters"
const FIRST_TOP_ID := "titan_first_top_shards_multiplier"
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
var _friendship: Friendship  # null without its table
var _tiers: Array = []  # rows, damage rising
var _ranks: Array = []  # rows, best first
var _balanced_level := 0
var _exhausted_count := 0
var _first_top_multiplier := 1
var _titans: Array[Dictionary] = []
var _elements := {}  # boss id -> element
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
	if tables.has("friendship"):
		_friendship = Friendship.new(loader, tables)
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
		_elements[row["id"]] = enemies[row["id"]]["element"]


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


## The element of a Titan of the rotation, "" for another id.
func boss_element(boss_id: String) -> String:
	return _elements.get(boss_id, "")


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
	var tired := exhausted(state, day)
	for unit: Dictionary in team:
		if unit.get("monster_id", "") in tired:
			result["errors"].append("monster \"%s\" is exhausted this week" % unit["monster_id"])
	if not result["errors"].is_empty():
		return result
	var input := _combat_input(state, team, boss, (_day_number(day) + 3) / 7, balanced)
	var combat_log := _engine.simulate(input)
	if combat_log.is_empty():
		result["errors"].append_array(_engine.errors)
		return result
	var score: int = combat_log["events"][-1]["score"]
	state.record_duos(HiddenLinks.seen_in(combat_log), now)
	var power := _power.of_units(input["teams"]["player"],
			input.get("storyteller", {}).get("player", {}))
	state.batch(func() -> void:
		state.record_titan_attempt(result["week"], day, score, left - 1, now, balanced)
		_pay_tiers(state, result, balanced, now)
		_dailies.record_fight(state, input, combat_log, now)
		if _friendship:
			result["hearts"] = _friendship.after_log(state, input, combat_log, now))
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
	var input := _input(player, boss, fight_seed)
	# Balanced modes: knowledge beats stats, no gear.
	if not balanced:
		CombatLogValidator.add_storyteller(input, state.get_storyteller_bonus())
	return input


## The C1 input of the C1 units `player` against `boss`.
func _input(player: Array, boss: Dictionary, fight_seed: int) -> Dictionary:
	var enemy := {"monster_id": boss["boss_id"], "source": "enemies", "level": boss["level"],
			"row": BOSS_CELL.y, "col": BOSS_CELL.x}
	var input := {"version": CombatLogValidator.input_version(player, CombatLogValidator.BOSS_RULES_VERSION),
			"mode": "boss", "seed": fight_seed,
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
## that mode. A top 100 rank also needs `team`, the ranked C1 units (the leaderboard row): its top
## damage dealers rest the next week. Returns the reasons it was refused; empty on success. Weeks
## are claimed in order.
func claim_rank(state: PlayerState, week: String, rank: int, total: int, now: int,
		balanced := false, team := []) -> PackedStringArray:
	var reward := rank_reward(rank, total)
	if reward.is_empty():
		return PackedStringArray(["rank %d of %d has no reward" % [rank, total]])
	if week >= week_of(GameDay.of(now)):
		return PackedStringArray(["week %s is not over" % week])
	var in_top := rank <= _top_rank()
	var tired := top_damage_dealers(team, week) if in_top else PackedStringArray()
	if in_top and tired.is_empty():
		return PackedStringArray(["a top %d rank needs its ranked team" % _top_rank()])
	var shards: int = reward["mist_shards"]
	if in_top and state.get_legends()["first_top_100_week"] == "":
		shards *= _first_top_multiplier
	var paid := [false]
	state.batch(func() -> void:
		paid[0] = state.claim_titan_rank(week, reward["scales"], shards, now, balanced,
				reward["mist_thread"])
		if paid[0] and in_top:
			state.record_top_100(week, week_of(_next_week_day(week)), tired, now))
	return PackedStringArray() if paid[0] \
			else PackedStringArray(["week %s cannot be claimed" % week])


## The monsters that cannot fight the Titan on the game day `day`.
func exhausted(state: PlayerState, day: String) -> PackedStringArray:
	var legends := state.get_legends()
	if legends["fatigue_week"] != week_of(day):
		return PackedStringArray()
	return PackedStringArray(legends["exhausted"])


## The monsters of `team` (C1 units) that removed the most HP and shields from the Titan of `week`,
## by replaying that fight. [] when the team cannot fight.
func top_damage_dealers(team: Array, week: String) -> PackedStringArray:
	var day := _next_week_day(week, 0)
	var boss := of_day(day)
	if boss.is_empty() or team.is_empty():
		return PackedStringArray()
	var input := _input(team.duplicate(true), boss, (_day_number(day) + 3) / 7)
	var combat_log := _engine.simulate(input)
	if combat_log.is_empty():
		return PackedStringArray()
	var damage := {}  # uid -> HP and shields removed from the enemy
	var hp := {}
	for event: Dictionary in combat_log["events"]:
		if event["type"] == "spawn":
			hp[event["actor"]["uid"]] = event["hp"]
		elif event["type"] == "heal":
			hp[event["targets"][0]["uid"]] = event["hp"]
		elif event["type"] == "damage":
			var target: Dictionary = event["targets"][0]
			var removed: int = event["absorbed"] + hp[target["uid"]] - event["hp"]
			hp[target["uid"]] = event["hp"]
			var actor: Variant = event["actor"]
			if target["side"] == "enemy" and actor != null and actor["side"] == "player":
				damage[actor["uid"]] = damage.get(actor["uid"], 0) + removed
	var order := range(team.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var first: int = damage.get("p%d" % a, 0)
		var second: int = damage.get("p%d" % b, 0)
		return first > second or (first == second and a < b))
	var result := PackedStringArray()
	for index: int in order.slice(0, _exhausted_count):
		result.append(team[index]["monster_id"])
	return result


## The Monday `weeks` weeks after the one starting the ISO week "YYYY-Www".
static func _next_week_day(week: String, weeks := 1) -> String:
	# January 4th is always in week 1.
	var fourth := _day_number(week.left(4) + "-01-04")
	var monday := fourth - posmod(fourth + 3, 7) + (week.right(2).to_int() - 1 + weeks) * 7
	return Time.get_date_string_from_unix_time(monday * DAY_SECONDS)


## The last rank of the top 100 reward.
func _top_rank() -> int:
	for row: Dictionary in _ranks:
		if row["max_rank"] > 0:
			return row["max_rank"]
	return 0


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
	_exhausted_count = int(balance.get(EXHAUSTED_ID, {}).get("value", 0))
	_first_top_multiplier = int(balance.get(FIRST_TOP_ID, {}).get("value", 0))
	if _exhausted_count < 1 or _exhausted_count * 2 > PlayerState.EXHAUSTED_MAX \
			or _first_top_multiplier < 1:
		loader.errors.append("balance: invalid legend fatigue values")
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
