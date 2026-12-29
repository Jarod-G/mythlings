class_name EconomySimulator
extends RefCounted
## Progression of the play profiles of `sim_profiles.csv` (E9-3, GDD §6), day by day, through the
## real rules: expeditions, campaign wins and sweeps, then spending (levels, awakening, relics).
## Power = the power budget of the team (without kits) over its budget fully upgraded; talents are
## alternatives and do not count. Captures use their expected rate, so a run has no randomness.

## DataLoader tables needed on top of the campaign's.
const OWN_TABLES: Array[String] = ["sim_profiles", "awakening", "relic_stats", "well_floors",
		"titan_ranks"]
const DAY := 86400
## balance.csv ids, by field.
const SETTING_IDS := {
	"fight_minutes": "sim_fight_minutes",
	"sweep_minutes": "sim_sweep_minutes",
	"level_margin": "sim_level_margin",
	"bench_size": "sim_bench_size",
	"power_target": "sim_power_target",
	"max_days": "sim_max_days",
}

var fight_minutes := 0.0
var sweep_minutes := 0.0
var level_margin := 0.0
var bench_size := 0.0
var power_target := 0.0
var max_days := 0.0
## False to play the days without the Storyteller gear.
var with_gear := true

var _gear: GearSimulation
var _campaign: Campaign
var _catalog: MonsterCatalog
var _capture: CaptureRules
var _leveling: Leveling
var _upgrades: Upgrades
var _expeditions: Expeditions
var _profiles: Array = []
var _sweeps := 0
var _growth := 0.0
var _economy := {}


## `tables` holds the tables of Campaign (CombatEngine.TABLES and Campaign.OWN_TABLES) and
## OWN_TABLES. Missing values go to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var balance: Dictionary = tables.get("balance", {})
	var economy: Dictionary = tables.get("economy", {})
	_economy = economy
	_campaign = Campaign.new(loader, tables)
	_catalog = MonsterCatalog.new(loader, tables.get("monsters", {}), tables.get("skills", {}),
			balance)
	_capture = CaptureRules.new(loader, tables.get("capture", {}))
	_leveling = Leveling.new(loader, balance, {}, tables.get("campaign_levels", {}))
	_upgrades = Upgrades.new(loader, tables.get("awakening", {}), tables.get("relic_stats", {}),
			balance)
	_expeditions = Expeditions.new(loader, economy)
	_profiles = tables.get("sim_profiles", {}).values()
	_gear = GearSimulation.new(loader, tables)
	_sweeps = int(economy.get(Campaign.SWEEP_LIMIT_ID, {}).get("value", 0))
	_growth = balance.get("stat_growth_per_level", {}).get("value", 0.0)
	for field: String in SETTING_IDS:
		var id: String = SETTING_IDS[field]
		if balance.has(id):
			set(field, float(balance[id]["value"]))
		else:
			loader.errors.append("balance: missing value \"%s\"" % id)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> EconomySimulator:
	var tables := {}
	for table: String in CombatEngine.TABLES + Campaign.OWN_TABLES + OWN_TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return EconomySimulator.new(loader, tables)


## {rarity: assumed share of the hooked fish landed on the bar} (#994, `sim_fishing_win_*`).
func fishing_win_rates() -> Dictionary:
	var rates := {}
	for rarity in Fishing.RARITIES:
		rates[rarity] = _number("sim_fishing_win_" + rarity)
	return rates


## {currency: amount} the least a day earns outside fishing: one full bench expedition (gold), the
## quests and their chest (cloth, shards) and the Echo attempts (thread).
func daily_floor() -> Dictionary:
	return {
		"gold": bench_size * _number("expedition_gold_per_monster_hour")
				* _number("expedition_max_hours"),
		"cloth": _number("daily_quest_count") * _number("cloth_quest")
				+ _number("quest_chest_cloth"),
		"mist_thread": _number("echo_daily_attempts") * _number("mist_thread_echo_attempt"),
		"awakening_shards": _number("quest_chest_awakening_shards"),
	}


func _number(id: String) -> float:
	return float(_economy.get(id, {}).get("value", 0.0))


func profiles() -> Array:
	return _profiles.duplicate(true)


## "faster", "on_target", "slower" or "not_reached" (`days` 0).
static func verdict(days: int, target_min: int, target_max: int) -> String:
	if days <= 0:
		return "not_reached"
	if days < target_min:
		return "faster"
	return "on_target" if days <= target_max else "slower"


## One line per profile of `rows` (the result of `run`) that is not "on_target", for the CI check
## of the pacing targets (E13-6); empty when every profile is on target.
static func off_target(rows: Array) -> PackedStringArray:
	var lines := PackedStringArray()
	for row: Dictionary in rows:
		if row["verdict"] != "on_target":
			lines.append("%s (%d min/day): %s, %d days for %d to %d" % [row["id"],
					row["minutes_per_day"], row["verdict"], row["days"], row["target_min_days"],
					row["target_max_days"]])
	return lines


## One row per profile, see `run_profile`.
func run() -> Array:
	return _profiles.map(run_profile)


## {id, minutes_per_day, days (0 if not reached), target_min_days, target_max_days, verdict, and
## the team at day `target_max_days` (or the last day run): power, level, stars, relic_plus, and
## the first day of each gear rarity and of the full Mythic +10 (rare_day ... maxed_day, 0 if never
## or without gear)}.
func run_profile(profile: Dictionary) -> Dictionary:
	var team := _team()
	var state := _new_state(team)
	var fragments := {}  # monster id -> expected fragments not yet whole
	var row := {"id": profile["id"], "minutes_per_day": profile["minutes_per_day"], "days": 0,
			"target_min_days": profile["target_min_days"],
			"target_max_days": profile["target_max_days"], "rare_day": 0, "epic_day": 0,
			"legendary_day": 0, "mythic_day": 0, "maxed_day": 0}
	var cleared := [0]  # campaign levels won at least once
	var snapshot := {}
	var collections: int = profile["collections_per_day"]
	for day in range(1, int(max_days) + 1):
		var start := (day - 1) * DAY
		for i in collections:
			_expeditions.collect(state, _catalog, start + (i + 1) * DAY / collections)
		var now := day * DAY
		var before: int = cleared[0]
		var wins := _farm(state, team, fragments, profile["minutes_per_day"], now, cleared)
		if with_gear:
			_gear.earn(state, day, wins, cleared[0] - before, now)
		# The pacing profiles beat no Titan: they measure a player who spends well, and the levels a
		# Titan opens (#890) are optional. `BalanceAudit`, which fights the campaign, does buy them.
		_spend(state, team, _leveling.level_cap((day - 1) / 7), now)
		if with_gear:
			_gear.note_milestones(state, day, row)
		var power := _power(state, team)
		if day <= profile["target_max_days"]:
			snapshot = _snapshot(state, team, power)
		if row["days"] == 0 and power >= power_target:
			row["days"] = day
		if row["days"] > 0 and day >= profile["target_max_days"] \
				and (not with_gear or row["maxed_day"] > 0):
			break
	row.merge(snapshot)
	row["verdict"] = verdict(row["days"], row["target_min_days"], row["target_max_days"])
	return row


## The first five commons.
func _team() -> Array:
	return Array(_catalog.ids()).filter(func(id: String) -> bool:
		return _catalog.get_def(id).rarity == "common").slice(0, PlayerState.TEAM_SIZE_MAX)


## A new player owning `team` (saved as the team) and the next monsters as a bench.
func _new_state(team: Array) -> PlayerState:
	var bench := Array(_catalog.ids()).filter(func(id: String) -> bool:
		return not id in team).slice(0, int(bench_size))
	var data := PlayerState.new_game(0).to_dict()
	for id: String in team + bench:
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": 0}
	for i in team.size():
		data["team"].append({"monster_id": team[i], "row": i / PlayerState.GRID_COLS,
				"col": i % PlayerState.GRID_COLS})
	return PlayerState.from_dict(data)


## The day's wins, all on one level (`_farm_level`). Sweeps come first.
func _farm(state: PlayerState, team: Array, fragments: Dictionary, minutes: int, now: int,
		cleared: Array) -> int:
	var sweeps := mini(_sweeps, floori(minutes / sweep_minutes))
	var wins := sweeps + floori((minutes - sweeps * sweep_minutes) / fight_minutes)
	if wins <= 0:
		return 0
	var level := _farm_level(state, team)
	cleared[0] = maxi(cleared[0], _campaign.level_ids().find(level["id"]) + 1)
	state.add_currency("gold", wins * level["gold"], now)
	state.grant_win_souls(wins * level["souls"], _leveling, now)
	for id: String in level["captures"]:
		if not id in team:
			continue
		fragments[id] = fragments.get(id, 0.0) \
				+ wins * _fragments_per_win(_catalog.get_def(id).rarity)
		var whole := floori(fragments[id])
		if state.add_fragments(id, whole, now):
			fragments[id] -= whole
	return wins


## The hardest level whose enemies are not above the team's lowest level (minus the margin),
## preferring one that drops the team monster furthest from its next star.
func _farm_level(state: PlayerState, team: Array) -> Dictionary:
	var lowest := PlayerState.LEVEL_MAX
	var target: String = team[0]
	for id: String in team:
		lowest = mini(lowest, state.get_monster(id)["level"])
		if _awakening_progress(state, id) < _awakening_progress(state, target):
			target = id
	var best := {}
	var with_target := {}
	for level_id in _campaign.level_ids():
		var level := _campaign.level(level_id)
		if not best.is_empty() and level["enemy_level"] > lowest - level_margin:
			continue
		best = level
		if target in level["captures"]:
			with_target = level
	return best if with_target.is_empty() else with_target


## Orders monsters by stars, then fragments held.
static func _awakening_progress(state: PlayerState, id: String) -> Array:
	return [state.get_monster(id)["stars"], state.get_fragments(id)]


## Average duplicate fragments of one win, the Thread of Fate included.
func _fragments_per_win(rarity: String) -> float:
	var chance := _capture.chance(rarity)
	var wins := float(_capture.guaranteed_at(rarity))
	if chance > 0.0:
		wins = (1.0 - pow(1.0 - chance, wins)) / chance
	return _capture.duplicate_fragments(rarity) / wins


## Levels (lowest monster first), then stars, then relics (lowest first) with the gold left.
func _spend(state: PlayerState, team: Array, weekly_cap: int, now: int) -> void:
	var levelled := true
	while levelled:
		levelled = false
		var order := team.duplicate()
		order.sort_custom(func(a: String, b: String) -> bool:
			return state.get_monster(a)["level"] < state.get_monster(b)["level"])
		for id: String in order:
			if state.level_up(id, _leveling, weekly_cap, now).is_empty():
				levelled = true
				break
	for id: String in team:
		while state.awaken(_catalog.get_def(id), _upgrades, now).is_empty():
			pass
	# Gear takes the gold before the relics: the worst case for monster progression.
	if with_gear:
		_gear.spend(state, now)
	while _buy_lowest_relic(state, team, now):
		pass


func _buy_lowest_relic(state: PlayerState, team: Array, now: int) -> bool:
	var best_id := ""
	var best_slot := 0
	var best_plus := PlayerState.RELIC_PLUS_MAX
	for id: String in team:
		var relics: Array = state.get_monster(id)["relics"]
		for slot in PlayerState.RELIC_SLOTS:
			var plus: int = -1 if relics[slot] == null else int(relics[slot]["plus"])
			if plus < best_plus:
				best_id = id
				best_slot = slot
				best_plus = plus
	if best_id == "":
		return false
	if best_plus < 0:
		return state.forge_relic(best_id, best_slot, _best_stat(best_id), _upgrades, now).is_empty()
	return state.upgrade_relic(best_id, best_slot, _upgrades, now).is_empty()


## The relic stat that adds the most power to a monster.
func _best_stat(id: String) -> String:
	var definition := _catalog.get_def(id)
	var best := ""
	var best_gain := -1.0
	for stat: String in Upgrades.RELIC_STATS:
		var gain: float = definition.get(stat) * _catalog.budget_weights[stat] \
				* _upgrades.relic_bonus(stat, PlayerState.RELIC_PLUS_MAX)
		if gain > best_gain:
			best = stat
			best_gain = gain
	return best


func _power(state: PlayerState, team: Array) -> float:
	var current := 0.0
	var full := 0.0
	for id: String in team:
		var definition := _catalog.get_def(id)
		var relic := {"stat": _best_stat(id), "plus": PlayerState.RELIC_PLUS_MAX}
		var maxed := {"level": PlayerState.LEVEL_MAX, "stars": PlayerState.STARS_MAX,
				"relics": [relic, relic]}
		current += _upgrades.combat_definition(definition, state.get_monster(id), _growth) \
				.budget_without_kit(_catalog.budget_weights)
		full += _upgrades.combat_definition(definition, maxed, _growth) \
				.budget_without_kit(_catalog.budget_weights)
	return current / full


func _snapshot(state: PlayerState, team: Array, power: float) -> Dictionary:
	var level := 0.0
	var stars := 0.0
	var plus := 0.0
	for id: String in team:
		var owned := state.get_monster(id)
		level += owned["level"]
		stars += owned["stars"]
		for relic: Variant in owned["relics"]:
			plus += 0.0 if relic == null else float(relic["plus"])
	return {"power": power, "level": level / team.size(), "stars": stars / team.size(),
			"relic_plus": plus / (team.size() * PlayerState.RELIC_SLOTS)}
