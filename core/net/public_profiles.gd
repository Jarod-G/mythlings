class_name PublicProfiles
extends RefCounted
## What the players show each other from a leaderboard (E6-43, C4 §9): publishes the player's own
## when it changed, and reads another's, kept 10 minutes in memory.

const DEFAULT_PATH := "user://net/public_profile_sent.json"
const CACHE_SECONDS := 600

var _url: String
var _anon_key: String
var _account: PlayerAccount
var _transport: Callable
## Where what the server took is kept, "" to keep nothing.
var _path: String
var _clock: Callable
var _taken := ""
var _busy := false
## player id -> {at, value}
var _read := {}


func _init(url: String, anon_key: String, account: PlayerAccount, transport: Callable,
		path: String = "", clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())) -> void:
	_url = url.trim_suffix("/")
	_anon_key = anon_key
	_account = account
	_transport = transport
	_path = path
	_clock = clock
	if path != "" and FileAccess.file_exists(path):
		_taken = FileAccess.get_file_as_string(path)


## The public fields of `state`, its team the one of the profile snapshot.
static func describe(state: PlayerState) -> Dictionary:
	var team := []
	for id: String in state.get_profile_snapshot()["team"]:
		var monster := state.get_monster(id)
		if not monster.is_empty():
			team.append({"id": id, "level": monster["level"], "stars": monster["stars"]})
	var worn := {}
	var equipped := state.get_equipped()
	for slot: String in PlayerState.GEAR_SLOTS:
		if equipped.get(slot) != null:
			var parts := str(equipped[slot]).split(":")
			worn[slot] = {"model": parts[0], "rarity": parts[1], "plus": int(parts[2])}
	return {"rank": state.get_storyteller_rank(), "captured": state.get_monster_ids().size(),
			"title_id": state.get_titles()["worn"], "team": team,
			"storyteller": {"look": state.get_appearance(), "worn": worn}}


## True when the server has `profile`: it took it now, or already had it.
func publish(profile: Dictionary) -> bool:
	if _busy:
		return false
	if not await _account.ensure():
		return false
	var wanted := _account.player_id() + JSON.stringify(profile)
	if wanted == _taken:
		return true
	_busy = true
	var reply := await _request(HTTPClient.METHOD_PATCH,
			"/rest/v1/players?select=id&id=eq." + _account.player_id().uri_encode(),
			{"public_profile": profile})
	var rows: Variant = _json(reply)
	var taken: bool = rows is Array and not rows.is_empty()
	if taken:
		_taken = wanted
		_write()
	_busy = false
	return taken


## {ok, pseudo (may be ""), avatar, rank, captured, title_id, team, storyteller}. `storyteller` is
## {look, equipped: slot -> item key or null}, {} when the player sent none. `ok` is false offline, for
## an unknown player, or before the player published anything.
func fetch(player_id: String) -> Dictionary:
	var cached: Dictionary = _read.get(player_id, {})
	if not cached.is_empty() and _clock.call() - cached["at"] < CACHE_SECONDS:
		return cached["value"]
	if not await _account.ensure():
		return {"ok": false}
	var data: Variant = _json(await _request(HTTPClient.METHOD_POST,
			"/rest/v1/rpc/player_public", {"p_player": player_id}))
	if not data is Dictionary or not data.get("profile") is Dictionary:
		return {"ok": false}
	var value := _clean(data)
	_read[player_id] = {"at": _clock.call(), "value": value}
	return value


## Another player's data: taken field by field, whatever it holds.
static func _clean(data: Dictionary) -> Dictionary:
	var profile: Dictionary = data["profile"]
	var team := []
	var units: Variant = profile.get("team")
	if units is Array:
		for unit: Variant in units.slice(0, PlayerState.TEAM_SIZE_MAX):
			if unit is Dictionary and unit.get("id") is String:
				team.append({"id": unit["id"], "level": _number(unit.get("level")),
						"stars": _number(unit.get("stars"))})
	var pseudo: Variant = data.get("pseudo")
	var title: Variant = profile.get("title_id")
	return {"ok": true, "pseudo": pseudo if pseudo is String else "",
			"avatar": _number(data.get("avatar")), "rank": _number(profile.get("rank")),
			"captured": _number(profile.get("captured")),
			"title_id": title if title is String else "", "team": team,
			"storyteller": _storyteller(profile.get("storyteller"))}


## The look and worn gear (C4 §9): a slot that does not have the expected shape is dropped. Unknown
## models and looks are the reader's to drop.
static func _storyteller(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {}
	var worn: Variant = value.get("worn")
	var equipped := {}
	for slot: String in PlayerState.GEAR_SLOTS:
		equipped[slot] = null
		var item: Variant = worn.get(slot) if worn is Dictionary else null
		if not item is Dictionary:
			continue
		var model: Variant = item.get("model")
		var rarity: Variant = item.get("rarity")
		var plus: Variant = item.get("plus")
		if model is String and not model.contains(":") and rarity is String \
				and rarity in PlayerState.GEAR_RARITIES and (plus is float or plus is int) \
				and plus >= 0 and plus <= PlayerState.GEAR_PLUS_MAX:
			equipped[slot] = "%s:%s:%d" % [model, rarity, int(plus)]
	var look: Variant = value.get("look")
	return {"look": look if look is String else "default", "equipped": equipped}


static func _number(value: Variant) -> int:
	return maxi(int(value), 0) if value is float or value is int else 0


## The parsed body of a success, else null.
func _json(reply: Dictionary) -> Variant:
	if reply["status"] == 401:
		_account.expire()
	if reply["status"] < 200 or reply["status"] >= 300:
		return null
	var json := JSON.new()
	return json.data if json.parse(reply["body"]) == OK else null


func _request(method: int, path: String, body: Dictionary) -> Dictionary:
	return await _transport.call(method, _url + path, PackedStringArray(["apikey: " + _anon_key,
			"Content-Type: application/json", "Authorization: Bearer " + _account.access_token(),
			"Prefer: return=representation"]), JSON.stringify(body))


func _write() -> void:
	if _path == "":
		return
	DirAccess.make_dir_recursive_absolute(_path.get_base_dir())
	var file := FileAccess.open(_path, FileAccess.WRITE)
	if file:
		file.store_string(_taken)
