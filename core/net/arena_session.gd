class_name ArenaSession
extends RefCounted
## The Arena as the game plays it (E6-41), over `Arena` (rules) and `ArenaApi` (server): pays the
## ended seasons once, sends the defense when it changed, keeps the offered opponents and the one
## free refresh of the day, and runs a fight from its start to its sent result.

const DEFAULT_PATH := "user://net/arena_session.json"
## The title of the best of a season.
const CHAMPION_TITLE := "arena_champion"
## An offer lasts 15 minutes on the server.
const OFFER_SECONDS := 900

var _arena: Arena
var _api: ArenaApi
## Where offers and what was sent are kept, "" to keep nothing.
var _path: String
var _clock: Callable
## `news`: paid seasons the player has not been shown yet.
var _kept := {"grade": "", "refreshed_day": "", "offers": [], "offered_at": 0, "sent": "", "sent_day": "",
		"news": []}


func _init(arena: Arena, api: ArenaApi, path: String = "",
		clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())) -> void:
	_arena = arena
	_api = api
	_path = path
	_clock = clock
	_load()


func rules() -> Arena:
	return _arena


## My standing, after paying what is owed: {ok, error, me, seasons: [{season, grade, rank, title,
## shards}] (paid now), late (Éclats of a result sent late)}.
func sync(state: PlayerState) -> Dictionary:
	var result := {"ok": false, "error": "", "me": {}, "seasons": [], "late": 0}
	var late := await _api.flush()
	if late.get("ok", false):
		result["late"] = _number(late["data"].get("reward"))
		_arena.pay(state, result["late"], _clock.call())
	var answer := await _api.me(late.get("ok", false))
	result["error"] = answer["error"]
	if not answer["ok"]:
		return result
	result["ok"] = true
	result["me"] = answer["data"]
	var ended: Variant = answer["data"].get("season_results")
	for season: Variant in ended if ended is Array else []:
		if not season is Dictionary:
			continue
		var id := str(season.get("season", ""))
		var grade := str(season.get("grade", ""))
		var shards := _arena.season_reward(grade)
		var champion: bool = season.get("title") == true
		if state.record_arena_season(id, grade, shards,
				CHAMPION_TITLE if champion else "", _clock.call()):
			var paid := {"season": id, "grade": grade, "rank": _number(season.get("rank")),
					"title": champion, "shards": shards}
			result["seasons"].append(paid)
			_kept["news"].append(paid)
			_write()
		if state.get_arena_seasons().has(id):
			await _api.ack_season(id)
	await upload_defense(state)
	return result


## Sends the Arena defense if it, or the gear, changed, and once a day. True when the server has it.
func upload_defense(state: PlayerState) -> bool:
	var upload := _arena.defense_upload(state)
	if upload.is_empty():
		return false
	var wanted := JSON.stringify(upload)
	var day := GameDay.of(_clock.call())
	if wanted == _kept["sent"] and day == _kept["sent_day"]:
		return true
	var answer := await _api.set_defense(upload)
	if answer["ok"]:
		_kept["sent"] = wanted
		_kept["sent_day"] = day
		_write()
	return answer["ok"]


## My grade and rating as the server has them: {grade, rating}, {} when it cannot be reached.
func standing() -> Dictionary:
	var answer := await _api.me()
	if not answer["ok"] or not answer["data"].get("rating") is float:
		return {}
	var rating := int(answer["data"]["rating"])
	return {"grade": _arena.grade_of(rating), "rating": rating}


## The same of another player, {} when unknown this season.
func standing_of(player_id: String) -> Dictionary:
	# The season is the Paris calendar month: the game day without its 04:00 start.
	var season := GameDay.of(_clock.call() + GameDay.RESET_SECONDS).left(7)
	var answer := await _api.public_rating(player_id, season)
	if not answer["ok"]:
		return {}
	return {"grade": _arena.grade_of(answer["rating"]), "rating": answer["rating"]}


## True when `grade` is above the last one seen here, once; the first grade seen is not news.
func take_new_grade(grade: String) -> bool:
	var seen: String = _kept["grade"]
	if seen == grade:
		return false
	_kept["grade"] = grade
	_write()
	var ids := _arena.grades().map(func(row: Dictionary) -> String: return row["id"])
	return seen != "" and ids.find(grade) > ids.find(seen)


## The seasons paid since the last call, to show once: a sync made elsewhere may have paid them.
func take_season_news() -> Array:
	var news: Array = _kept["news"]
	if not news.is_empty():
		_kept["news"] = []
		_write()
	return news


## The answer of `ArenaApi.leaderboard`.
func leaderboard() -> Dictionary:
	return await _api.leaderboard()


## {ok, error, opponents}: the ones already offered while they last, else new ones.
func opponents() -> Dictionary:
	if not _kept["offers"].is_empty() and _clock.call() - _kept["offered_at"] < OFFER_SECONDS:
		return {"ok": true, "error": "", "opponents": _kept["offers"].duplicate(true)}
	return await _fetch()


func can_refresh() -> bool:
	return _kept["refreshed_day"] != GameDay.of(_clock.call())


## Other opponents, once a day; `error` is "refresh_used" after that.
func refresh_opponents() -> Dictionary:
	if not can_refresh():
		return {"ok": false, "error": "refresh_used", "opponents": []}
	var answer := await _fetch()
	if answer["ok"]:
		_kept["refreshed_day"] = GameDay.of(_clock.call())
		_write()
	return answer


## Fights `offer` with `team` (C3 team format): {ok, error, fight (`Arena.fight`), delta, rating,
## reward, pending}. Nothing is counted when `error` is set, except "no_fight". With `pending`, the
## result waits for the network and `delta`, `rating` and `reward` are unknown.
func fight(state: PlayerState, team: Array, offer: Dictionary) -> Dictionary:
	var result := {"ok": false, "error": "", "fight": {}, "delta": 0, "rating": 0, "reward": 0,
			"pending": false}
	if _arena.units_of(state, team).size() != Arena.TEAM_SIZE:
		result["error"] = "team"
		return result
	if _number(offer.get("c1_version")) > ArenaApi.C1_VERSION:
		result["error"] = "outdated_version"
		return result
	var id := str(offer.get("fight_id", ""))
	var start := await _api.start(id)
	if not start["ok"]:
		result["error"] = start["error"]
		if start["error"] in ["fight_expired", "unknown_fight"]:
			_forget_offers()
		return result
	_forget_offers()
	var fought := _arena.fight(state, team, start["data"], _number(start["data"].get("seed")),
			_clock.call())
	if not fought["errors"].is_empty():
		result["error"] = "no_fight"
		return result
	result["ok"] = true
	result["fight"] = fought
	var answer := await _api.submit(id, fought)
	if answer["ok"]:
		result["delta"] = int(answer["data"].get("delta", 0))
		result["rating"] = _number(answer["data"].get("rating"))
		result["reward"] = _number(answer["data"].get("reward"))
		_arena.pay(state, result["reward"], _clock.call())
	else:
		result["pending"] = _api.has_pending()
	return result


func _fetch() -> Dictionary:
	var answer := await _api.opponents()
	if not answer["ok"]:
		return {"ok": false, "error": answer["error"], "opponents": []}
	var offers := []
	var listed: Variant = answer["data"].get("opponents")
	for offer: Variant in listed if listed is Array else []:
		if offer is Dictionary and offer.get("fight_id") is String:
			offers.append(offer)
	_kept["offers"] = offers
	_kept["offered_at"] = _clock.call()
	_write()
	return {"ok": true, "error": "", "opponents": offers.duplicate(true)}


func _forget_offers() -> void:
	_kept["offers"] = []
	_write()


static func _number(value: Variant) -> int:
	return maxi(int(value), 0) if value is float or value is int else 0


func _write() -> void:
	if _path == "":
		return
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file := FileAccess.open(_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_kept))


func _load() -> void:
	if _path == "" or not FileAccess.file_exists(_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(_path)) != OK or not json.data is Dictionary:
		return
	for key: String in _kept:
		var value: Variant = json.data.get(key)
		if typeof(_kept[key]) == TYPE_INT and value is float:
			_kept[key] = int(value)
		elif typeof(value) == typeof(_kept[key]):
			_kept[key] = value
