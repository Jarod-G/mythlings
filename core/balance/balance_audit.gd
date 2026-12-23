class_name BalanceAudit
extends EconomySimulator
## Plays a profile day by day through the real rules and fights (E13-1): expeditions, quests, new
## campaign levels, sweeps, Echo, Titan, Well, then replays; resources are spent as the economy
## simulator does, plus talents. The team stays the starter one, with its cells and no orders. Titan
## rank rewards need the server and are left out. Same data and profile give the same report.

# Weeks are whole.
@warning_ignore_start("integer_division")

const AUDIT_TABLES: Array[String] = ["starter_team", "talents", "talent_tiers", "well_floors",
		"echo_bosses", "titans", "titan_tiers", "titan_ranks", "quests", "region_chests"]
## Monday 2026-12-07 00:00 UTC.
const START := 1796601600
const SEED := 1
const HOUR := 3600
## Hours at which expeditions are collected, by collections per day.
const COLLECT_HOURS := {1: [20], 2: [8, 20], 3: [8, 13, 20]}
const PLAY_HOUR := 20
const WELL_MILESTONES: Array[int] = [10, 20, 50]

## Seeds used for the win rate of a level, at its first attempt.
var win_rate_runs := 20
## True to also try every placement of the team on each Guardian level, at its first attempt.
var placement_test := false

var _starter: StarterTeam
var _talents: Talents
var _well: Well
var _echo: Echo
var _titan: Titan
var _dailies: Dailies
var _unlocks: UnlockRules
var _region_chests: RegionChests
var _engine: CombatEngine
# The run in progress.
var _state: PlayerState
var _ids: Array = []  # the team's monster ids
var _fragments := {}
var _rng: Rng
var _report := {}
var _day := 0
var _minutes := 0.0
# Set while tuning: [target, guardian target], and the levels found.
var _tune_targets: Array = []
var _tuned := {}


func _init(loader: DataLoader, tables: Dictionary) -> void:
	super(loader, tables)
	_starter = StarterTeam.new(loader, tables.get("starter_team", {}), _catalog)
	_talents = Talents.new(loader, tables.get("talents", {}), tables.get("talent_tiers", {}),
			tables.get("balance", {}))
	_well = Well.new(loader, tables)
	_echo = Echo.new(loader, tables)
	_titan = Titan.new(loader, tables)
	_dailies = Dailies.new(loader, tables)
	_unlocks = UnlockRules.new(loader, tables.get("mode_unlocks", {}))
	_engine = CombatEngine.new(loader, tables)
	_region_chests = RegionChests.new(loader, _campaign, tables.get("region_chests", {}))


static func load_audit(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> BalanceAudit:
	var tables := {}
	for table: String in CombatEngine.TABLES + Campaign.OWN_TABLES + OWN_TABLES + AUDIT_TABLES:
		if not tables.has(table):
			tables[table] = loader.load_table(table, data_dir)
	return BalanceAudit.new(loader, tables)


## `profile` holds id, minutes_per_day and collections_per_day (1 to 3). Returns
## {profile, milestones (name -> first day, 0 if never), earned, spent and held (currency -> total; "essences"
## and "fragments" summed), captures {new, duplicate}, fights, sweeps, idle_minutes,
## levels (level id -> {tried_day, won_day (0 if never), losses, team_level, win_rate}),
## well (floor -> days lost on it), placement (Guardian level id -> share of the placements that
## win, only with `placement_test`), team_level, stars, well_floor, rank}.
func audit(profile: Dictionary, days: int) -> Dictionary:
	_rng = Rng.new(SEED)
	_state = PlayerState.new_game(START)
	_starter.grant(_state, START)
	_ids = _state.get_team().map(func(unit: Dictionary) -> String: return unit["monster_id"])
	_fragments = {}
	_report = {"profile": profile["id"], "milestones": {}, "earned": {}, "spent": {},
			"captures": {"new": 0, "duplicate": 0}, "fights": 0, "sweeps": 0,
			"idle_minutes": 0.0, "levels": {}, "well": {}, "placement": {}}
	for day in range(1, days + 1):
		_day = day
		_play_day(profile)
	var held := _holdings()
	for key: String in held:
		_report["earned"][key] = held[key] + _report["spent"].get(key, 0)
	_report["held"] = held
	_report.merge(_snapshot(_state, _ids, _power(_state, _ids)))
	_report["well_floor"] = _state.get_well_floor()
	_report["rank"] = _state.get_storyteller_rank()
	return _report.duplicate(true)


func _play_day(profile: Dictionary) -> void:
	var midnight := START + (_day - 1) * DAY
	for hour: int in COLLECT_HOURS[profile["collections_per_day"]]:
		_expeditions.collect(_state, _catalog, midnight + hour * HOUR)
	var now := midnight + PLAY_HOUR * HOUR
	_minutes = profile["minutes_per_day"]
	_dailies.refresh(_state, GameDay.of(now), _rng, now)
	_spend_all(now)
	_push_campaign(now)
	_sweep(now)
	_play_bosses(now)
	_climb_well(now)
	_replay(now)
	_dailies.claim_all(_state, now)
	_open_region_chests(now)
	_dailies.open_chest(_state, now)
	_spend_all(now)
	_note_milestones()


func _play_bosses(now: int) -> void:
	var day := GameDay.of(now)
	while _minutes >= fight_minutes and _echo.is_open(_state) \
			and _echo.attempts_left(_state, day) > 0:
		if not _fought(_echo.fight(_state, _state.get_team(), now)):
			break
	while _minutes >= fight_minutes and _titan.is_open(_state) \
			and _titan.attempts_left(_state, day) > 0:
		if not _fought(_titan.fight(_state, _state.get_team(), now)):
			break


func _open_region_chests(now: int) -> void:
	for region in _campaign.regions():
		for stars: int in _region_chests.thresholds(region):
			_region_chests.open(_state, region, stars, now)


## New levels in order, until a defeat.
func _push_campaign(now: int) -> void:
	while _minutes >= fight_minutes:
		var level_id := _campaign.current_level(_state)
		if _state.get_level_stars(level_id) > 0:
			return
		if not _report["levels"].has(level_id):
			_report["levels"][level_id] = {"tried_day": _day, "won_day": 0, "losses": 0,
					"team_level": _snapshot(_state, _ids, 0.0)["level"],
					"win_rate": _win_rate(level_id)}
			if placement_test and _campaign.level(level_id)["guardian"]:
				_report["placement"][level_id] = placement_share(level_id, _state)
			if not _tune_targets.is_empty():
				_tuned[level_id] = _tuned_level(level_id,
						_tune_targets[1] if _campaign.level(level_id)["guardian"] else _tune_targets[0])
		var result := _campaign.fight(_state, level_id, _rng, now)
		if not _fought(result):
			return
		_count_captures(result["captures"])
		if result["stars"] == 0:
			_report["levels"][level_id]["losses"] += 1
			return
		_report["levels"][level_id]["won_day"] = _day
		_spend_all(now)


## New floors, until a defeat.
func _climb_well(now: int) -> void:
	while _minutes >= fight_minutes and _well.is_open(_state) and _well.next_floor(_state) > 0:
		var result := _well.fight(_state, _state.get_team(), _rng, now)
		if not _fought(result):
			return
		if not result["won"]:
			_report["well"][result["floor"]] = _report["well"].get(result["floor"], 0) + 1
			return
		if not result["capture"].is_empty():
			_count_captures([result["capture"]])
		if result["floor"] in WELL_MILESTONES:
			_note("Well %d" % result["floor"], true)
		_spend_all(now)


## Sweeps of a 3 star level, as many as the day and the minutes allow.
func _sweep(now: int) -> void:
	var day := GameDay.of(now)
	while _minutes >= sweep_minutes and _campaign.sweeps_left(_state, day) > 0:
		var level_id := _best_level(Campaign.STARS_MAX)
		if level_id == "":
			break
		var result := _campaign.sweep(_state, level_id, day, _rng, now)
		if not result["errors"].is_empty():
			break
		_minutes -= sweep_minutes
		_report["sweeps"] += 1
		_count_captures(result["captures"])


## The minutes left, on the best won level.
func _replay(now: int) -> void:
	while _minutes >= fight_minutes:
		var level_id := _best_level(1)
		if level_id == "":
			break
		var result := _campaign.fight(_state, level_id, _rng, now)
		if not _fought(result):
			break
		_count_captures(result["captures"])
	_report["idle_minutes"] += _minutes


## The last level with at least `stars`, preferring one that drops the team monster furthest from
## its next star; "" when there is none.
func _best_level(stars: int) -> String:
	var target: String = _ids[0]
	for id: String in _ids:
		if _awakening_progress(_state, id) < _awakening_progress(_state, target):
			target = id
	var best := ""
	var with_target := ""
	for level_id in _campaign.level_ids():
		if _state.get_level_stars(level_id) >= stars:
			best = level_id
			if target in _campaign.level(level_id)["captures"]:
				with_target = level_id
	return best if with_target == "" else with_target


## Takes the time of a fight that happened; false when the mode refused it.
func _fought(result: Dictionary) -> bool:
	if not result["errors"].is_empty():
		return false
	_minutes -= fight_minutes
	_report["fights"] += 1
	return true


func _win_rate(level_id: String) -> float:
	var wins := 0
	for fight_seed in win_rate_runs:
		var combat_log := _engine.simulate(_campaign.combat_input(level_id, _state, fight_seed))
		wins += int(_campaign.stars_for(combat_log) > 0)
	return float(wins) / win_rate_runs


## Talents first (their only cost is essences, shared with awakening), then the simulator's order.
func _spend_all(now: int) -> void:
	var before := _holdings()
	for id: String in _ids:
		var definition := _catalog.get_def(id)
		for tier in range(1, PlayerState.TALENT_TIERS + 1):
			if _state.get_monster(id)["talents"][tier - 1] == null:
				_state.choose_talent(definition, tier,
						_talents.options(definition.role, tier)[0], _talents, now)
	_spend(_state, _ids, _leveling.level_cap((_day - 1) / 7), now)
	var after := _holdings()
	for key: String in before:
		_report["spent"][key] = _report["spent"].get(key, 0) + before[key] - after[key]


func _holdings() -> Dictionary:
	var held := {"essences": 0, "fragments": 0}
	for currency: String in PlayerState.CURRENCIES:
		held[currency] = _state.get_currency(currency)
	for element: String in PlayerState.ELEMENTS:
		held["essences"] += _state.get_essence(element)
	for id in _catalog.ids():
		held["fragments"] += _state.get_fragments(id)
	return held


func _count_captures(captures: Array) -> void:
	for capture: Dictionary in captures:
		if capture.get("captured", false):
			_report["captures"]["new" if capture["new"] else "duplicate"] += 1
			if capture["new"]:
				_note("first new capture", true)
				_note("first new %s" % _catalog.get_def(capture["monster_id"]).rarity, true)


func _note_milestones() -> void:
	for rarity: String in ["capture", "common", "rare", "epic", "legendary"]:
		_note("first new %s" % rarity, false)
	for number in WELL_MILESTONES:
		_note("Well %d" % number, false)
	var chapters := _campaign.chapters_done(_state)
	for mode in _unlocks.modes():
		_note("mode %s" % mode,
				_unlocks.is_unlocked(mode, _state.get_storyteller_rank(), chapters))
	for i in _campaign.regions().size():
		_note("region %d cleared" % (i + 1), chapters > i)
	for id: String in _ids:
		var owned := _state.get_monster(id)
		_note("first 5-star awakening", owned["stars"] >= PlayerState.STARS_MAX)
		_note("first team monster at level 30", owned["level"] >= 30)
		_note("first team monster at max level", owned["level"] >= PlayerState.LEVEL_MAX)


## Keeps the first day `reached` was true for `milestone`, 0 until then.
func _note(milestone: String, reached: bool) -> void:
	if _report["milestones"].get(milestone, 0) == 0:
		_report["milestones"][milestone] = _day if reached else 0


# --- Placement test (#737) -----------------------------------------------------------

## The share of the ways to place the team of `state` on the grid that win `level_id`: same
## monsters, levels and fight seed, only the cells change.
func placement_share(level_id: String, state: PlayerState) -> float:
	var input := _campaign.combat_input(level_id, state, 0)
	var team: Array = input["teams"]["player"]
	var placements := placements_of(team.size())
	var wins := 0
	for cells: Array in placements:
		for i in team.size():
			team[i]["row"] = cells[i].y
			team[i]["col"] = cells[i].x
		wins += int(_campaign.stars_for(_engine.simulate(input)) > 0)
	return float(wins) / placements.size()


## Every way to give `count` monsters distinct cells of the grid, as arrays of Vector2i.
static func placements_of(count: int) -> Array:
	var cells: Array = []
	for row in PlayerState.GRID_ROWS:
		for col in PlayerState.GRID_COLS:
			cells.append(Vector2i(col, row))
	var result: Array = [[]]
	for i in count:
		var longer: Array = []
		for chosen: Array in result:
			for cell: Vector2i in cells:
				if not cell in chosen:
					longer.append(chosen + [cell])
		result = longer
	return result


# --- Difficulty tuning (E13-4) ---------------------------------------------------------

## The enemy level of each campaign level that gives `target` win chance (`guardian_target` on a
## Guardian level) to the team the profile has when it first tries it: {level id -> level}. The
## profile plays its usual days on the current data, so the team path does not depend on the answer.
func tune_levels(profile: Dictionary, days: int, target: float, guardian_target: float) -> Dictionary:
	_tune_targets = [target, guardian_target]
	_tuned = {}
	audit(profile, days)
	_tune_targets = []
	return _tuned.duplicate()


## The enemy level whose win rate is closest to `target`: the rate only falls as the level rises.
func _tuned_level(level_id: String, target: float) -> int:
	var low := 1
	var high: int = PlayerState.LEVEL_MAX
	while low < high:
		var middle := (low + high) / 2
		if _win_rate_at(level_id, middle) > target:
			low = middle + 1
		else:
			high = middle
	var below := maxi(low - 1, 1)
	return below if absf(_win_rate_at(level_id, below) - target) \
			< absf(_win_rate_at(level_id, low) - target) else low


func _win_rate_at(level_id: String, enemy_level: int) -> float:
	var wins := 0
	for fight_seed in win_rate_runs:
		var input := _campaign.combat_input(level_id, _state, fight_seed)
		for unit: Dictionary in input["teams"]["enemy"]:
			unit["level"] = enemy_level
		wins += int(_campaign.stars_for(_engine.simulate(input)) > 0)
	return float(wins) / win_rate_runs
