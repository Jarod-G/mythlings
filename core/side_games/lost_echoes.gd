class_name LostEchoes
extends RefCounted
## "Les Échos perdus" (E17-11, #663): ten floors a week, climbed in order, with one modifier of
## the week the team has to respect. Enemies have fixed levels, whatever the player's power; the
## player's levels, stars, relics, talents and gear count. Floors come from
## `side_lost_echoes.csv`, modifiers from `side_lost_echoes_modifiers.csv`, progress lives in
## PlayerState (C3 §7).

const GAME_ID := "lost_echoes"
const MODE := "tower"
const TABLES: Array[String] = ["side_lost_echoes", "side_lost_echoes_modifiers"]
## What a floor may pay, by the PlayerState currency id.
const REWARD_COLUMNS: Array[String] = ["gold", "cloth", "mist_thread", "awakening_shards"]

var _friendship: Friendship  # null without its table
var _engine: CombatEngine
var _catalog: MonsterCatalog
var _floors: Array[Dictionary] = []
var _modifiers: Array[Dictionary] = []


## `tables` holds the CombatEngine tables and TABLES.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	_engine = CombatEngine.new(loader, tables)
	if tables.has("friendship"):
		_friendship = Friendship.new(loader, tables)
	_catalog = MonsterCatalog.new(loader, tables.get("monsters", {}), tables.get("skills", {}),
			tables.get("balance", {}))
	for row: Dictionary in tables.get("side_lost_echoes", {}).values():
		var problems: PackedStringArray = []
		var enemies := EnemyTeam.parse(row["enemies"], _catalog, problems)
		if not problems.is_empty() or row["enemy_level"] < 1:
			loader.errors.append("side_lost_echoes %s: bad floor" % row["id"])
			continue
		var rewards := {}
		for currency in REWARD_COLUMNS:
			if row[currency] > 0:
				rewards[currency] = row[currency]
		_floors.append({"floor": _floors.size() + 1, "enemies": enemies,
				"enemy_level": row["enemy_level"], "rewards": rewards})
	for row: Dictionary in tables.get("side_lost_echoes_modifiers", {}).values():
		if not row["max_rarity"] in MonsterDef.RARITIES \
				or not (row["banned_role"] == "" or row["banned_role"] in MonsterDef.ROLES):
			loader.errors.append("side_lost_echoes_modifiers: invalid \"%s\"" % row["id"])
			continue
		var modifier := row.duplicate()
		modifier["name_key"] = "lost_echoes.%s.name" % row["id"]
		_modifiers.append(modifier)
	if _floors.is_empty() or _modifiers.is_empty():
		loader.errors.append("side_lost_echoes: no floor or no modifier")


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> LostEchoes:
	var tables := {}
	for table: String in CombatEngine.TABLES + TABLES + Friendship.OWN_TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return LostEchoes.new(loader, tables)


func floor_count() -> int:
	return _floors.size()


## {floor, enemies, enemy_level, rewards} of floor `number` (1 first), {} outside the climb.
func floor_at(number: int) -> Dictionary:
	if number < 1 or number > _floors.size():
		return {}
	return _floors[number - 1].duplicate(true)


## The modifier of `week` ("YYYY-Www"): {id, max_rarity, banned_role, distinct_elements,
## name_key}; they follow each other week after week.
func modifier_of(week: String) -> Dictionary:
	if _modifiers.is_empty():
		return {}
	var number := week.left(4).to_int() * 53 + week.right(2).to_int()
	return _modifiers[posmod(number, _modifiers.size())].duplicate()


## Today's {week, floor (highest cleared)}; nothing is stored.
func view(state: PlayerState, day: String) -> Dictionary:
	var week := Titan.week_of(day)
	var entry := state.get_side_game(GAME_ID)
	# A clock set back keeps the stored week: no floor pays twice.
	if entry.is_empty() or week > entry["week"]:
		return {"week": week, "floor": 0}
	return entry


## Why the owned monster `id` may not climb in `week`: "rarity", "role" or "".
func banned(id: String, week: String) -> String:
	if not _catalog.has(id):
		return ""
	var modifier := modifier_of(week)
	var definition := _catalog.get_def(id)
	if MonsterDef.RARITIES.find(definition.rarity) \
			> MonsterDef.RARITIES.find(modifier.get("max_rarity", "")):
		return "rarity"
	return "role" if definition.role == modifier.get("banned_role", "") else ""


## Why `team` (C3 team format) may not climb in `week`; empty when it may.
func team_errors(state: PlayerState, team: Array, week: String) -> PackedStringArray:
	var errors: PackedStringArray = []
	var modifier := modifier_of(week)
	var rarest := MonsterDef.RARITIES.find(modifier.get("max_rarity", ""))
	var elements := {}
	if team.size() != CombatLogValidator.PLAYER_TEAM_SIZE:
		errors.append("a team has %d monsters" % CombatLogValidator.PLAYER_TEAM_SIZE)
	for unit: Dictionary in team:
		var id: String = unit.get("monster_id", "")
		if not state.owns(id) or not _catalog.has(id):
			errors.append("monster \"%s\" is not owned" % id)
			continue
		var definition := _catalog.get_def(id)
		if MonsterDef.RARITIES.find(definition.rarity) > rarest:
			errors.append("%s is too rare this week" % id)
		if definition.role == modifier["banned_role"]:
			errors.append("no %s this week" % definition.role)
		if modifier["distinct_elements"] == 1 and elements.has(definition.element):
			errors.append("one monster per element this week")
		elements[definition.element] = true
	return errors


## Fights the next floor with `team` in the week of `now`; retries are free, each floor pays once.
## Returns {errors, floor, won, rewards, input, log}; `errors` non-empty means nothing was fought.
func fight(state: PlayerState, team: Array, now: int) -> Dictionary:
	var entry := view(state, GameDay.of(now))
	var number: int = entry["floor"] + 1
	var result := {"errors": team_errors(state, team, entry["week"]), "floor": number,
			"won": false, "rewards": {}, "input": {}, "log": {}}
	if number > floor_count():
		result["errors"].append("every floor of the week is cleared")
	if not result["errors"].is_empty():
		return result
	var target := floor_at(number)
	var input := _combat_input(state, team, target, _seed(entry["week"], number))
	var combat_log := _engine.simulate(input)
	if combat_log.is_empty():
		result["errors"].append_array(_engine.errors)
		return result
	result["input"] = input
	result["log"] = combat_log
	state.record_duos(HiddenLinks.seen_in(combat_log), now)
	if _friendship:
		result["hearts"] = _friendship.after_log(state, input, combat_log, now)
	if combat_log["events"][-1]["winner"] != "player":
		return result
	entry["floor"] = number
	result["errors"] = state.save_side_game(GAME_ID, entry, target["rewards"], [], now)
	if result["errors"].is_empty():
		result["won"] = true
		result["rewards"] = target["rewards"]
	return result


func _combat_input(state: PlayerState, team: Array, target: Dictionary, fight_seed: int) -> Dictionary:
	var player := []
	for spec: Dictionary in team:
		var unit := spec.duplicate(true)
		var owned := state.get_monster(unit["monster_id"])
		for key: String in ["level", "stars", "relics", "talents"]:
			unit[key] = owned[key]
		player.append(unit)
	var enemy := []
	for spec: Dictionary in target["enemies"]:
		var unit: Dictionary = spec.duplicate()
		unit["level"] = target["enemy_level"]
		enemy.append(unit)
	var input := {"version": CombatLogValidator.input_version(player, 3), "mode": MODE,
			"seed": fight_seed, "teams": {"player": player, "enemy": enemy}}
	CombatLogValidator.add_storyteller(input, state.get_storyteller_bonus())
	return input


static func _seed(week: String, number: int) -> int:
	return (week.left(4).to_int() * 100 + week.right(2).to_int()) * 100 + number
