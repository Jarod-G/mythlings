class_name Campaign
extends RefCounted
## The campaign (E5-1, GDD §2): regions of levels from `campaign_levels.csv`, played in order.
## A won level gets 1 to 3 stars from the KO of the player team, gives gold, Souls and a capture roll
## per monster of its list; a 3 star level can be swept (same rewards, no fight) within the daily
## limit of `economy.csv`. Progress lives in PlayerState.
##
## Level ids come in file order: region by region, each from level 1 up. A region is a chapter,
## finished when its last level is won.

## DataLoader tables the campaign needs on top of the engine's.
const OWN_TABLES: Array[String] = ["campaign_levels", "capture", "economy", "quests",
		"catchup_wind",
		"mode_unlocks", "friendship", "level_rules"]
const SWEEP_LIMIT_ID := "campaign_sweep_daily_limit"
## balance.csv ids: the most KO of the player team for each star count.
const TWO_STAR_KO_ID := "campaign_two_star_max_ko"
const THREE_STAR_KO_ID := "campaign_three_star_max_ko"
## balance.csv: the rules stay off (0) until the screens that explain them (#1042).
const RULES_ON_ID := "level_rules_on"
const STARS_MAX := PlayerState.LEVEL_STARS_MAX
## The mode team of the levels that take fewer monsters (the `bridge` rule).
const BRIDGE_TEAM := "bridge"

var _engine: CombatEngine
var _dailies: Dailies  # null without the quest tables
var _friendship: Friendship  # null without its table
var _catch_up: CatchUp
## The server's reference rank, 0 while unknown: it drives the Wind of the Ancients.
var reference_rank := 0
var _catalog: MonsterCatalog
var _capture: CaptureRules
var _leveling: Leveling
var _levels := {}  # id -> level
var _regions := {}  # region -> ids, in file order
var _sweep_limit := 0
var _cloth_first := 0
var _cloth_win := 0
var _two_star_max_ko := 0
var _three_star_max_ko := 0


## `tables` holds the DataLoader tables of CombatEngine.TABLES and OWN_TABLES. Invalid levels are
## skipped; every problem goes to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var balance: Dictionary = tables.get("balance", {})
	_engine = CombatEngine.new(loader, tables)
	_catch_up = CatchUp.new(loader, tables.get("catchup_wind", {}))
	if tables.has("quests"):
		_dailies = Dailies.new(loader, tables)
	if tables.has("friendship"):
		_friendship = Friendship.new(loader, tables)
	_catalog = MonsterCatalog.new(loader, tables.get("monsters", {}), tables.get("skills", {}), balance)
	_capture = CaptureRules.new(loader, tables.get("capture", {}))
	_leveling = Leveling.new(loader, balance)
	_sweep_limit = _value(loader, tables.get("economy", {}), "economy", SWEEP_LIMIT_ID)
	_cloth_first = _value(loader, tables.get("economy", {}), "economy", "cloth_campaign_first_win")
	_cloth_win = _value(loader, tables.get("economy", {}), "economy", "cloth_campaign_win")
	_two_star_max_ko = _value(loader, balance, "balance", TWO_STAR_KO_ID)
	_three_star_max_ko = _value(loader, balance, "balance", THREE_STAR_KO_ID)
	var rows: Dictionary = tables.get("campaign_levels", {})
	var rules: Dictionary = {}
	if tables.get("balance", {}).get(RULES_ON_ID, {}).get("value", 0.0) > 0.0:
		rules = tables.get("level_rules", {})
	for id: String in rows:
		var parsed := _parse_level(loader, rows[id])
		if parsed.is_empty():
			continue
		_add_rule(loader, parsed, rules.get(id, {}))
		_levels[id] = parsed
		if not _regions.has(parsed["region"]):
			_regions[parsed["region"]] = PackedStringArray()
		_regions[parsed["region"]].append(id)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Campaign:
	var tables := {}
	for table: String in CombatEngine.TABLES + OWN_TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return Campaign.new(loader, tables)


## The Wind of the Ancients factor `state` gets now, 1 when there is none.
func wind(state: PlayerState) -> float:
	return _catch_up.multiplier(state.get_storyteller_rank(), reference_rank)


## Region ids, in play order.
func regions() -> PackedStringArray:
	return PackedStringArray(_regions.keys())


## The key of a region name never shown while the Mist hides it (#808).
const HIDDEN_REGION_KEY := "ui.region.hidden"


## Whether the player has reached `region`: its first level is open.
func is_region_open(region: String, state: PlayerState) -> bool:
	var ids: PackedStringArray = _regions.get(region, PackedStringArray())
	return not ids.is_empty() and is_unlocked(ids[0], state)


## The translation key of the name of `region`: the only way a screen names one (#808).
static func region_key(region: String, open: bool, short := false) -> String:
	if not open:
		return HIDDEN_REGION_KEY
	return "region.%s.%s" % [region, "short" if short else "name"]


## The regions whose last Guardian `state` has beaten, in play order (#870).
func beaten_regions(state: PlayerState) -> Array:
	return Array(regions()).filter(func(region: String) -> bool:
		var ids := region_level_ids(region)
		return state.get_level_stars(ids[ids.size() - 1]) > 0)


## The player monster that gave the last blow of a C1 log (the `by` of the last enemy death), ""
## when no player unit did.
static func last_blow(combat_log: Dictionary) -> String:
	var monsters := {}
	var by: Variant = null
	for event: Dictionary in combat_log.get("events", []):
		var actor: Variant = event.get("actor")
		if event["type"] == "spawn" and actor["side"] == "player":
			monsters[actor["uid"]] = event["monster_id"]
		elif event["type"] == "death" and actor["side"] == "enemy":
			by = event.get("by")
	return monsters.get(by, "") if by is String else ""


## Level ids of `region`, in play order.
func region_level_ids(region: String) -> PackedStringArray:
	return _regions.get(region, PackedStringArray()).duplicate()


## Every level id, in play order.
func level_ids() -> PackedStringArray:
	return PackedStringArray(_levels.keys())


## The units `state` brings to `level_id`: the saved team; on a bridge level the team saved for it
## (else the saved one), cut to what the bridge takes.
func team_for(level_id: String, state: PlayerState) -> Array:
	var data: Dictionary = _levels.get(level_id, {})
	if data.get("rule", "") != CombatLogValidator.RULE_BRIDGE:
		return state.get_team()
	var team := state.get_mode_team(BRIDGE_TEAM)
	if team.is_empty():
		team = state.get_team()
	return team.slice(0, data["rule_value"])


## Copy of a level, {} if unknown: {rule ("" without one), rule_value, base_level, id, region, number, guardian, enemy_level,
## enemies: [{monster_id, row, col}], captures: [monster id], gold, souls (per win)}.
func level(level_id: String) -> Dictionary:
	return _levels.get(level_id, {}).duplicate(true)


## The first level is open; each other one opens when the level before it is won.
func is_unlocked(level_id: String, state: PlayerState) -> bool:
	var ids := level_ids()
	var index := ids.find(level_id)
	return index == 0 or (index > 0 and state.get_level_stars(ids[index - 1]) > 0)


## The level to win to open `level_id`, "" for the first one and an unknown one.
func previous_level(level_id: String) -> String:
	var ids := level_ids()
	var index := ids.find(level_id)
	return ids[index - 1] if index > 0 else ""


## The level to play after `level_id` (the next one, across regions) if it is open, else "".
func next_level(level_id: String, state: PlayerState) -> String:
	var ids := level_ids()
	var index := ids.find(level_id)
	if index < 0 or index + 1 >= ids.size() or not is_unlocked(ids[index + 1], state):
		return ""
	return ids[index + 1]


## The level to play now: the first one open and not won, else the last one.
func current_level(state: PlayerState) -> String:
	var ids := level_ids()
	for id in ids:
		if state.get_level_stars(id) == 0:
			return id
	return ids[ids.size() - 1] if not ids.is_empty() else ""


## Levels of `region` not won yet; 0 for a finished or unknown region.
func levels_left(region: String, state: PlayerState) -> int:
	var left := 0
	for id: String in _regions.get(region, PackedStringArray()):
		if state.get_level_stars(id) == 0:
			left += 1
	return left


## Chapters finished, as `UnlockRules.is_unlocked` takes them: regions whose last level is won.
func chapters_done(state: PlayerState) -> int:
	var done := 0
	for region: String in _regions:
		var ids: PackedStringArray = _regions[region]
		if state.get_level_stars(ids[ids.size() - 1]) > 0:
			done += 1
	return done


## Stars of a C1 log: 0 unless the player won, then more for fewer KO in the player team.
func stars_for(combat_log: Dictionary) -> int:
	var ko := 0
	var won := false
	for event: Dictionary in combat_log.get("events", []):
		if event["type"] == "death" and event["actor"]["side"] == "player":
			ko += 1
		elif event["type"] == "end":
			won = event["winner"] == "player"
	if not won:
		return 0
	if ko <= _three_star_max_ko:
		return STARS_MAX
	return 2 if ko <= _two_star_max_ko else 1


## The C1 input of `level_id` for the saved team (`team_for`), with each monster's level, stars, relics and
## talents. {} for an unknown level; an incomplete team gives an input the engine refuses.
func combat_input(level_id: String, state: PlayerState, fight_seed: int) -> Dictionary:
	if not _levels.has(level_id):
		return {}
	var data: Dictionary = _levels[level_id]
	var player := []
	for unit: Dictionary in team_for(level_id, state):
		var owned := state.get_monster(unit["monster_id"])
		for key: String in ["level", "stars", "relics", "talents"]:
			unit[key] = owned[key]
		player.append(unit)
	var enemy := []
	for spec: Dictionary in data["enemies"]:
		var unit := spec.duplicate()
		unit["level"] = data["enemy_level"]
		enemy.append(unit)
	var input := {"version": CombatLogValidator.input_version(player, 3), "mode": "tower",
			"seed": fight_seed, "teams": {"player": player, "enemy": enemy}}
	CombatLogValidator.add_storyteller(input, state.get_storyteller_bonus())
	if data["rule"] != "":
		input["rule"] = {"id": data["rule"], "value": data["rule_value"]}
		input["version"] = maxi(input["version"], CombatLogValidator.RULE_VERSION)
	return input


## Fights an open level with the saved team and applies the outcome in one change of `state`. The
## fight seed and the capture rolls come from `rng`. Returns {errors, input, log, stars, gold, souls,
## captures, hearts (friendship gained)}; `errors` non-empty means nothing was fought. A defeat
## changes only the friendship and the duos seen.
func fight(state: PlayerState, level_id: String, rng: Rng, now: int) -> Dictionary:
	var result := _empty_result()
	result["input"] = {}
	result["log"] = {}
	if not is_unlocked(level_id, state):
		result["errors"].append("level \"%s\" is not open" % level_id)
		return result
	var input := combat_input(level_id, state, rng.int_range(0, 0x7fffffff))
	var combat_log := _engine.simulate(input)
	if combat_log.is_empty():
		result["errors"].append_array(_engine.errors)
		return result
	result["input"] = input
	result["log"] = combat_log
	state.record_duos(HiddenLinks.seen_in(combat_log), now)
	result["stars"] = stars_for(combat_log)
	if result["stars"] == 0 and _friendship:
		result["hearts"] = _friendship.after_log(state, input, combat_log, now)
	if result["stars"] > 0:
		var first := state.get_level_stars(level_id) == 0
		state.batch(func() -> void:
			state.add_currency("cloth", _cloth_first if first else _cloth_win, now)
			state.record_level_stars(level_id, result["stars"], now)
			var region: String = _levels[level_id]["region"]
			if first and level_id == _regions[region][-1]:
				state.record_guardian_win(region, last_blow(combat_log), now)
			_reward(state, _levels[level_id], result, rng, now)
			if _dailies:
				_dailies.record_fight(state, input, combat_log, now)
			if _friendship:
				result["hearts"] = _friendship.after_log(state, input, combat_log, now))
	return result


## The one a Guardian level is known by: the rarest monster it gives.
func guardian_of(level_id: String) -> String:
	var rarities: Array = MonsterDef.RARITIES
	var rarest := ""
	for id: String in _levels[level_id]["captures"]:
		if rarest == "" or rarities.find(_catalog.get_def(id).rarity) \
				> rarities.find(_catalog.get_def(rarest).rarity):
			rarest = id
	return rarest


## What a win of `level_id` would give now: {gold, souls, xp (Storyteller), cloth}.
func preview_gains(level_id: String, state: PlayerState) -> Dictionary:
	var data: Dictionary = _levels[level_id]
	var rank := state.get_storyteller_rank()
	var souls := _catch_up.boost(data["souls"], rank, reference_rank)
	return {"gold": _catch_up.boost(data["gold"], rank, reference_rank), "souls": souls,
			"xp": souls,
			"cloth": _cloth_first if state.get_level_stars(level_id) == 0 else _cloth_win}


## Sweeps still available on the game day `day` ("YYYY-MM-DD").
func sweeps_left(state: PlayerState, day: String) -> int:
	return maxi(_sweep_limit - state.get_sweeps_used(day), 0)


## Instant win of a 3 star level on the game day `day`: the rewards and captures of a fight, for
## the saved team. Returns {errors, stars, gold, souls, captures}; nothing changes on an error.
func sweep(state: PlayerState, level_id: String, day: String, rng: Rng, now: int) -> Dictionary:
	var result := _empty_result()
	if not _levels.has(level_id) or state.get_level_stars(level_id) < STARS_MAX:
		result["errors"].append("level \"%s\" needs %d stars to be swept" % [level_id, STARS_MAX])
	if sweeps_left(state, day) <= 0:
		result["errors"].append("no sweep left today")
	if state.get_team().is_empty():
		result["errors"].append("no team to reward")
	if not PlayerState.is_day(day):
		result["errors"].append("\"%s\" is not a game day" % day)
	if not result["errors"].is_empty():
		return result
	result["stars"] = STARS_MAX
	state.batch(func() -> void:
		state.count_sweep(day, now)
		state.add_currency("cloth", _cloth_win, now)
		_reward(state, _levels[level_id], result, rng, now)
		if _dailies:
			_dailies.record_sweep(state, team_for(level_id, state), now)
		if _friendship:
			result["hearts"] = _friendship.after_fight(state, team_for(level_id, state).map(
					func(unit: Dictionary) -> String: return unit["monster_id"]), true, 1, now))
	return result


# --- internals -----------------------------------------------------------------------

static func _empty_result() -> Dictionary:
	return {"errors": PackedStringArray(), "stars": 0, "gold": 0, "souls": 0, "captures": []}


## Gives `data`'s gold and Souls and one capture roll per listed monster, and
## writes them in `result`.
func _reward(state: PlayerState, data: Dictionary, result: Dictionary, rng: Rng,
		now: int) -> void:
	var rank := state.get_storyteller_rank()
	result["gold"] = _catch_up.boost(data["gold"], rank, reference_rank)
	result["souls"] = _catch_up.boost(data["souls"], rank, reference_rank)
	state.add_currency("gold", result["gold"], now)
	state.grant_win_souls(result["souls"], _leveling, now)
	for monster_id: String in data["captures"]:
		var capture := state.roll_capture(_catalog.get_def(monster_id), _capture,
				data["guardian"], rng, now)
		result["captures"].append(capture)


## The rule of a level (`level_rules.csv`), which also gives the enemy level the level has with it.
func _add_rule(loader: DataLoader, parsed: Dictionary, row: Dictionary) -> void:
	parsed["base_level"] = parsed["enemy_level"]  # how hard the level is, rule included
	parsed["rule"] = ""
	parsed["rule_value"] = 0
	if row.is_empty():
		return
	if not row["rule"] in CombatLogValidator.RULES or row["value"] < 1 or row["value"] > 60 \
			or row["enemy_level"] < 1 or row["enemy_level"] > parsed["enemy_level"]:
		loader.errors.append("level_rules: invalid rule of \"%s\"" % parsed["id"])
		return
	parsed["rule"] = row["rule"]
	parsed["rule_value"] = row["value"]
	parsed["enemy_level"] = row["enemy_level"]


static func _value(loader: DataLoader, table: Dictionary, table_name: String, id: String) -> int:
	if not table.has(id):
		loader.errors.append("%s: missing value \"%s\"" % [table_name, id])
		return 0
	return int(table[id]["value"])


## The level of a CSV row, or {} (with the reasons in `loader.errors`) when it is invalid.
## `enemies` is read by `EnemyTeam`; `captures` lists monster ids separated by ";".
func _parse_level(loader: DataLoader, row: Dictionary) -> Dictionary:
	var problems: PackedStringArray = []
	if row["number"] < 1 or row["enemy_level"] < 1 or row["gold"] <= 0 or row["souls"] <= 0:
		problems.append("number, enemy_level, gold and souls must be > 0")
	var enemies := EnemyTeam.parse(row["enemies"], _catalog, problems)
	var captures := Array((row["captures"] as String).split(";", false))
	if captures.is_empty():
		problems.append("no monster to capture")
	for monster_id: String in captures:
		if not _catalog.has(monster_id):
			problems.append("unknown capture \"%s\"" % monster_id)
		elif not _capture.can_drop(_catalog.get_def(monster_id).rarity, row["guardian"]):
			problems.append("\"%s\" cannot be captured here" % monster_id)
	if not problems.is_empty():
		for problem in problems:
			loader.errors.append("campaign_levels: %s: %s" % [row["id"], problem])
		return {}
	var parsed := row.duplicate()
	parsed["enemies"] = enemies
	parsed["captures"] = captures
	return parsed
