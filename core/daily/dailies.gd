class_name Dailies
extends RefCounted
## Daily quests (E5-5, GDD §2), open at the Storyteller Rank of `mode_unlocks` "quests". Each
## game day draws quests from `quests.csv`, at most two per kind and only ones the player's
## monsters can do. Progress lives in PlayerState.

const OWN_TABLES: Array[String] = ["quests", "monsters", "skills", "balance", "mode_unlocks",
		"economy"]
const MODE := "quests"
const COUNT_ID := "daily_quest_count"
## The rewards of the chest of the day, each an economy.csv row "quest_chest_<reward>".
const CHEST_REWARDS: Array[String] = ["scales", "awakening_shards", "cloth"]
const KINDS: Array[String] = ["win", "win_element", "win_role", "ultimates", "flawless"]
const MAX_PER_KIND := 2

var _catalog: MonsterCatalog
var _unlocks: UnlockRules
var _leveling: Leveling
var _quests := {}  # id -> row
## Cloth each claimed quest adds to its own reward.
var _cloth := 0
var _count := 0
var _chest := {}  # reward -> amount
## What the last draw of a new day gave from a chest left closed, {} if none.
var chest_given := {}


## `tables` holds the DataLoader tables OWN_TABLES. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, tables: Dictionary) -> void:
	var balance: Dictionary = tables.get("balance", {})
	_catalog = MonsterCatalog.new(loader, tables.get("monsters", {}), tables.get("skills", {}),
			balance)
	_unlocks = UnlockRules.new(loader, tables.get("mode_unlocks", {}))
	_leveling = Leveling.new(loader, balance)
	_count = int(tables.get("economy", {}).get(COUNT_ID, {}).get("value", 0))
	_cloth = int(tables.get("economy", {}).get("cloth_quest", {}).get("value", 0))
	for reward in CHEST_REWARDS:
		var id := "quest_chest_%s" % reward
		var row: Dictionary = tables.get("economy", {}).get(id, {})
		if row.is_empty() or row["value"] < 0:
			loader.errors.append("economy: missing value \"%s\"" % id)
		_chest[reward] = int(row.get("value", 0))
	if _count <= 0:
		loader.errors.append("economy: missing value \"%s\"" % COUNT_ID)
	for row: Dictionary in tables.get("quests", {}).values():
		var targets: Array = {"win_element": MonsterDef.ELEMENTS,
				"win_role": MonsterDef.ROLES}.get(row["kind"], [""])
		if not row["kind"] in KINDS or not row["target"] in targets or row["goal"] < 1:
			loader.errors.append("quests: invalid quest \"%s\"" % row["id"])
			continue
		_quests[row["id"]] = row


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Dailies:
	var tables := {}
	for table: String in OWN_TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return Dailies.new(loader, tables)


func quest_ids() -> PackedStringArray:
	return PackedStringArray(_quests.keys())


func cloth_per_quest() -> int:
	return _cloth


## Copy of a quest, {} if unknown: {id, kind, target (element, role or ""), goal, scales,
## awakening_shards, xp (Storyteller)}.
func quest(id: String) -> Dictionary:
	return _quests.get(id, {}).duplicate()


func is_open(state: PlayerState) -> bool:
	return _unlocks.is_unlocked(MODE, state.get_storyteller_rank(), 0)


## Draws the quests of the game day `day` if it is later than the drawn one. True if it drew.
func refresh(state: PlayerState, day: String, rng: Rng, now: int) -> bool:
	chest_given = {}
	if not is_open(state) or day <= state.get_dailies()["day"]:
		return false
	# A chest earned and left closed is given before the day it belongs to goes.
	chest_given = open_chest(state, now)
	var pool := Array(quest_ids()).filter(func(id: String) -> bool:
		return _can_do(state, _quests[id]))
	rng.shuffle(pool)
	var picked := PackedStringArray()
	var kinds := {}
	for id: String in pool:
		var kind: String = _quests[id]["kind"]
		if picked.size() < _count and kinds.get(kind, 0) < MAX_PER_KIND:
			kinds[kind] = kinds.get(kind, 0) + 1
			picked.append(id)
	# Too few monsters for a varied draw: fill up whatever the kind.
	for id: String in pool:
		if picked.size() < _count and not id in picked:
			picked.append(id)
	return state.set_daily_quests(day, picked, now)


## What the chest of the day holds: {scales, awakening_shards, cloth}.
func chest() -> Dictionary:
	return _chest.duplicate()


## True when every quest of the drawn day is claimed and its chest is still closed.
func chest_ready(state: PlayerState) -> bool:
	var dailies := state.get_dailies()
	return not dailies["chest"] and not dailies["quests"].is_empty() and dailies["quests"].all(
			func(entry: Dictionary) -> bool: return entry["claimed"])


## Opens the chest of the day. Returns what it paid, {} when it was not ready.
func open_chest(state: PlayerState, now: int) -> Dictionary:
	if not chest_ready(state) or not state.pay_quest_chest(_chest["scales"],
			_chest["awakening_shards"], _chest["cloth"], now):
		return {}
	return chest()


## Counts a fight (C1 input and log) in the quests, if they are the ones of the game day of `now`.
## Call it once per fight.
func record_fight(state: PlayerState, input: Dictionary, combat_log: Dictionary, now: int) -> void:
	var won := false
	var ultimates := 0
	var ko := 0
	for event: Dictionary in combat_log.get("events", []):
		if event["type"] == "end":
			won = event["winner"] == "player"
		elif event.get("actor") != null and event["actor"]["side"] == "player":
			ultimates += 1 if event["type"] == "ultimate" else 0
			ko += 1 if event["type"] == "death" else 0
	_record(state, input["teams"]["player"], won, ultimates, ko, now)


## Counts a sweep by `team` as a won fight, with no ultimate and not flawless.
func record_sweep(state: PlayerState, team: Array, now: int) -> void:
	_record(state, team, true, 0, 1, now)


func _record(state: PlayerState, team: Array, won: bool, ultimates: int, ko: int, now: int) -> void:
	if state.get_dailies()["day"] != GameDay.of(now):
		return
	state.batch(func() -> void:
		for entry: Dictionary in state.get_dailies()["quests"]:
			var row: Dictionary = _quests.get(entry["id"], {})
			if row.is_empty():
				continue
			var amount := _amount(row, team, won, ultimates, ko)
			state.add_quest_progress(entry["id"], amount, row["goal"], now))


## Pays a finished quest of the day. Returns the reasons it was refused; empty on success.
func claim(state: PlayerState, id: String, now: int) -> PackedStringArray:
	var row: Dictionary = _quests.get(id, {})
	if row.is_empty() or not state.claim_quest(id, row["goal"], row["scales"],
			row["awakening_shards"], row["xp"], _leveling, now, _cloth):
		return PackedStringArray(["quest \"%s\" cannot be claimed" % id])
	return PackedStringArray()


## The finished quests of the state that still wait to be claimed.
func claimable_ids(state: PlayerState) -> PackedStringArray:
	var ids := PackedStringArray()
	for entry: Dictionary in state.get_dailies()["quests"]:
		var row: Dictionary = _quests.get(entry["id"], {})
		if not row.is_empty() and not entry["claimed"] and entry["progress"] >= row["goal"]:
			ids.append(entry["id"])
	return ids


## Pays every finished quest in one change. Returns the sums paid {scales, awakening_shards, xp
## (Storyteller), cloth}, {} when there was nothing to claim.
func claim_all(state: PlayerState, now: int) -> Dictionary:
	var paid := {}
	state.batch(func() -> void:
		for id in claimable_ids(state):
			if claim(state, id, now).is_empty():
				for reward: String in ["scales", "awakening_shards", "xp"]:
					paid[reward] = paid.get(reward, 0) + _quests[id][reward]
				paid["cloth"] = paid.get("cloth", 0) + _cloth)
	return paid


func _can_do(state: PlayerState, row: Dictionary) -> bool:
	if row["target"] == "":
		return true
	return Array(state.get_monster_ids()).any(func(id: String) -> bool:
		return _matches(row, id))


func _matches(row: Dictionary, monster_id: String) -> bool:
	if not _catalog.has(monster_id):
		return false
	var definition := _catalog.get_def(monster_id)
	var value := definition.element if row["kind"] == "win_element" else definition.role
	return value == row["target"]


## What one fight adds to a quest.
func _amount(row: Dictionary, team: Array, won: bool, ultimates: int, ko: int) -> int:
	match row["kind"]:
		"ultimates":
			return ultimates
		"win":
			return 1 if won else 0
		"flawless":
			return 1 if won and ko == 0 else 0
	return 1 if won and team.any(func(unit: Dictionary) -> bool:
		return _matches(row, unit["monster_id"])) else 0
