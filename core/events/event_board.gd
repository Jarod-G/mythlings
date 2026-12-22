class_name EventBoard
extends RefCounted
## What the Événements tab lists (E11-10, E17-1), from `events.csv`, one row per event: `screen` is
## the screen it opens ("" while it is not built), `unlock` the `mode_unlocks.csv` row that opens it
## ("" for none), `reset` when its attempts or progress renew ("daily", "weekly" or "" for never),
## `period` the tab that holds it, `order` its place there between events of one status, `art` the
## icon shown while it has no boss.

const RESETS := ["", "daily", "weekly"]
const PERIODS: Array[String] = ["daily", "weekly", "monthly"]
## In screen order: something to do now, nothing for now, done for the period, not built, locked.
const STATUSES: Array[String] = ["playable", "waiting", "done", "soon", "locked"]
const DAY_SECONDS := 86400

var _rows: Array[Dictionary] = []
var _unlocks: UnlockRules
var _echo: Echo
var _titan: Titan
var _well: Well
var _campaign: Campaign
var _mine: Mine
var _garden: Garden
var _fishing: Fishing
var _challenge: Challenge
var _race: Race
var _lost: LostEchoes
var _hunt: RareHunt
var _capture: CaptureRules
var _catalog: MonsterCatalog


## `table` is the DataLoader "events" table. Invalid rows go to `loader.errors`. The other rules
## are only needed by `states`.
func _init(loader: DataLoader, table: Dictionary, unlocks: UnlockRules, echo: Echo = null,
		titan: Titan = null, well: Well = null, campaign: Campaign = null, mine: Mine = null,
		garden: Garden = null, fishing: Fishing = null, challenge: Challenge = null,
		race: Race = null, lost: LostEchoes = null, hunt: RareHunt = null,
		capture: CaptureRules = null, catalog: MonsterCatalog = null) -> void:
	_unlocks = unlocks
	_echo = echo
	_titan = titan
	_well = well
	_campaign = campaign
	_mine = mine
	_garden = garden
	_fishing = fishing
	_challenge = challenge
	_race = race
	_lost = lost
	_hunt = hunt
	_capture = capture
	_catalog = catalog
	for id: String in table:
		var row: Dictionary = table[id]
		if not row["reset"] in RESETS:
			loader.errors.append("events: %s: unknown reset \"%s\"" % [id, row["reset"]])
		elif not row["period"] in PERIODS:
			loader.errors.append("events: %s: unknown period \"%s\"" % [id, row["period"]])
		elif row["unlock"] != "" and not row["unlock"] in unlocks.modes():
			loader.errors.append("events: %s: unknown mode \"%s\"" % [id, row["unlock"]])
		else:
			_rows.append(row)
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["order"] < b["order"])


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> EventBoard:
	return EventBoard.new(loader, loader.load_table("events", data_dir),
			UnlockRules.load_from(loader, data_dir), Echo.load_from(loader, data_dir),
			Titan.load_from(loader, data_dir), Well.load_from(loader, data_dir),
			Campaign.load_from(loader, data_dir), Mine.load_from(loader, data_dir),
			Garden.load_from(loader, data_dir), Fishing.load_from(loader, data_dir),
			Challenge.load_from(loader, data_dir), Race.load_from(loader, data_dir),
			LostEchoes.load_from(loader, data_dir), RareHunt.load_from(loader, data_dir),
			CaptureRules.load_from(loader, data_dir), MonsterCatalog.load_from(loader, data_dir))


## Every event at the Unix time `now`, by `order`: {id, screen, unlock, period, art, locked, open
## (built and unlocked), reset_in (seconds to its renewal; 0 if it never renews or is not open)}.
func entries(rank: int, chapters_done: int, now: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row in _rows:
		var mode: String = row["unlock"]
		var locked := mode != "" and not _unlocks.is_unlocked(mode, rank, chapters_done)
		var open: bool = row["screen"] != "" and not locked
		var reset: String = row["reset"]
		var reset_in := 0
		if open and reset != "":
			reset_in = GameDay.next_reset(now, reset == "weekly") - now
		result.append({"id": row["id"], "screen": row["screen"], "unlock": mode,
				"period": row["period"], "art": row["art"], "locked": locked, "open": open,
				"reset_in": reset_in})
	return result


## `entries` for `state` with what the cards show, sorted by status (STATUSES), then `order`:
## {status, alert (an attempt waits), attempts_left, attempts_max (0 without attempts), progress,
## total (0 without progress), boss_id, element, affix ("" without), picks, picks_max, row, rows
## (the mine, 0 elsewhere), plots_ready, plots_growing, plots_empty (open ones), ready_in (seconds to
## the next harvest, 0 when none grows) (the garden), best_turns (the challenge, 0 until won), placing
## (the race, 0 until run), level_id, region (the key of its name), rare_chance (the rare hunt: `boss_id` is its monster)}.
func states(state: PlayerState, now: int) -> Array[Dictionary]:
	var rank := state.get_storyteller_rank()
	var day := GameDay.of(now)
	var sorted: Array[Dictionary] = []
	var by_status := {}
	for entry in entries(rank, _campaign.chapters_done(state), now):
		entry.merge({"status": "soon", "alert": false, "attempts_left": 0, "attempts_max": 0,
				"progress": 0, "total": 0, "boss_id": "", "element": "", "affix": "", "picks": 0,
				"picks_max": 0, "row": 0, "rows": 0, "plots_ready": 0, "plots_growing": 0,
				"plots_empty": 0, "ready_in": 0, "best_turns": 0, "placing": 0,
				"level_id": "", "region": "", "rare_chance": 0.0})
		_fill(entry, state, day, now)
		if entry["locked"]:
			entry["status"] = "locked"
			entry["alert"] = false
		by_status.get_or_add(entry["status"], []).append(entry)
	for status in STATUSES:
		sorted.append_array(by_status.get(status, []))
	return sorted


## Events of `period` with an attempt waiting.
static func alerts(states_list: Array, period: String) -> int:
	return states_list.filter(func(entry: Dictionary) -> bool:
			return entry["period"] == period and entry["alert"]).size()


## Seconds until the tab `period` starts over: the next game day, the next Monday, or the first game
## day of next month.
func period_reset_in(period: String, now: int) -> int:
	if period == "weekly":
		return GameDay.next_reset(now, true) - now
	var next := GameDay.next_reset(now) - now
	if period == "daily":
		return next
	var date := Time.get_datetime_dict_from_unix_time(
			Time.get_unix_time_from_datetime_string(GameDay.of(now)))
	var first := "%04d-%02d-01" % [date["year"] + int(date["month"] == 12), date["month"] % 12 + 1]
	@warning_ignore("integer_division")
	var days: int = (Time.get_unix_time_from_datetime_string(first)
			- Time.get_unix_time_from_datetime_string(GameDay.of(now))) / DAY_SECONDS
	return next + (days - 1) * DAY_SECONDS


## What the built screens say about an open or locked event; a locked one still shows its boss.
func _fill(entry: Dictionary, state: PlayerState, day: String, now: int) -> void:
	match entry["screen"]:
		"rare_hunt":
			if _hunt == null or _hunt.monster_of(now) == "":
				return
			var monster: MonsterDef = _catalog.get_def(_hunt.monster_of(now))
			var place := RareHunt.place_of(monster.id, _campaign, state)
			entry["boss_id"] = monster.id
			entry["element"] = monster.element
			entry["level_id"] = place["level_id"]
			# A region still in the Mist keeps its name (#808).
			entry["region"] = Campaign.region_key(place["region"],
					_campaign.is_region_open(place["region"], state))
			entry["rare_chance"] = _capture.rare_chance_of(monster.id, monster.rarity, now)
			var owned := state.get_monster(monster.id)
			if not owned.is_empty() and owned["rare_colours"]:
				entry["status"] = "done"
			else:
				entry["status"] = "waiting" if place["level_id"] == "" else "playable"
		"arena":
			# The fights left are the server's: the card asks for them (#558).
			entry["status"] = "playable"
		"challenge":
			if _challenge == null:
				return
			var today := _challenge.view(state, day)
			entry["best_turns"] = today["best_turns"]
			entry["alert"] = not today["done"]
			entry["status"] = "done" if today["done"] else "playable"
		"race":
			if _race == null:
				return
			var run := _race.view(state, day)
			entry["placing"] = run["placing"]
			entry["affix"] = _race.of_day(run["day"])["course"]["id"]
			entry["alert"] = run["entry"] == null
			entry["status"] = "playable" if entry["alert"] else "done"
		"lost_echoes":
			if _lost == null:
				return
			var climb := _lost.view(state, day)
			entry["progress"] = climb["floor"]
			entry["total"] = _lost.floor_count()
			entry["affix"] = _lost.modifier_of(climb["week"])["id"]
			entry["alert"] = climb["floor"] < entry["total"]
			entry["status"] = "playable" if entry["alert"] else "done"
		"well":
			var number := _well.next_floor(state)
			entry["total"] = _well.floor_count()
			entry["progress"] = entry["total"] if number == 0 else number - 1
			entry["boss_id"] = _guardian_from(number)
			entry["status"] = "done" if number == 0 else "playable"
		"echo":
			var today := _echo.of_day(day)
			entry["boss_id"] = today["boss_id"]
			entry["element"] = today["element"]
			entry["attempts_left"] = _echo.attempts_left(state, day)
			entry["attempts_max"] = _echo.daily_attempts()
			entry["alert"] = entry["attempts_left"] > 0
			entry["status"] = "playable" if entry["alert"] else "done"
		"titan":
			var week := _titan.of_day(day)
			entry["boss_id"] = week["boss_id"]
			entry["element"] = _titan.boss_element(week["boss_id"])
			entry["affix"] = week["affix"]
			entry["attempts_left"] = _titan.attempts_left(state, day)
			entry["attempts_max"] = _titan.attempt_limit()
			entry["alert"] = entry["attempts_left"] > 0
			# Attempts come back each day of the week.
			entry["status"] = "playable" if entry["alert"] else "waiting"
		"fishing":
			if _fishing == null:
				return
			var casts := _fishing.view(state, day)
			entry["attempts_left"] = casts["casts_left"]
			entry["attempts_max"] = _fishing.casts_per_day()
			entry["alert"] = casts["casts_left"] > 0
			entry["status"] = "playable" if entry["alert"] else "done"
		"garden":
			if _garden == null:
				return
			for plot in _garden.view(state, now):
				if not plot["unlocked"]:
					continue
				if plot["seed"] == "":
					entry["plots_empty"] += 1
				elif plot["ready"]:
					entry["plots_ready"] += 1
				else:
					entry["plots_growing"] += 1
					entry["ready_in"] = plot["ready_in"] if entry["ready_in"] == 0 							else mini(entry["ready_in"], plot["ready_in"])
			entry["alert"] = entry["plots_ready"] > 0
			entry["status"] = "playable" if entry["alert"] or entry["plots_empty"] > 0 else "waiting"
		"mine":
			if _mine == null:
				return
			var mine := _mine.view(state, day)
			entry["picks"] = mine["picks"]
			entry["picks_max"] = _mine.picks_per_day()
			entry["row"] = _mine.row_reached(mine)
			entry["rows"] = _mine.height()
			entry["alert"] = mine["picks"] > 0 and not mine["chest_taken"]
			entry["status"] = "done" if mine["chest_taken"] else ("playable" if entry["alert"] else "waiting")


## The Guardian of the first floor from `number` that has one, else of the last one.
func _guardian_from(number: int) -> String:
	var last := ""
	for floor_number in range(1, _well.floor_count() + 1):
		var capture: String = _well.get_floor(floor_number)["capture"]
		if capture == "":
			continue
		last = capture
		if number > 0 and floor_number >= number:
			break
	return last
