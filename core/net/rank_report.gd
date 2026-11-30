class_name RankReport
extends RefCounted
## Tells the server the player's Storyteller Rank (E6-5): the weekly job takes the median of the
## active players as the reference rank of the catch-up bonus. Sent at launch and resume, which also
## marks the player as active. Nothing is kept: a report that fails leaves with the next one.

var _account: PlayerAccount
var _url: String
var _anon_key: String
var _transport: Callable
var _busy := false


func _init(url: String, anon_key: String, account: PlayerAccount, transport: Callable) -> void:
	_url = url.trim_suffix("/")
	_anon_key = anon_key
	_account = account
	_transport = transport


## True when the server took the rank.
func send(rank: int) -> bool:
	if _busy:
		return false
	_busy = true
	var taken := false
	if await _account.ensure():
		var reply: Dictionary = await _transport.call(HTTPClient.METHOD_PATCH,
				_url + "/rest/v1/players?id=eq." + _account.player_id().uri_encode(),
				PackedStringArray(["apikey: " + _anon_key, "Content-Type: application/json",
				"Authorization: Bearer " + _account.access_token(),
				"Prefer: return=minimal"]), JSON.stringify({"storyteller_rank": rank}))
		if reply["status"] == 401:
			_account.expire()
		taken = reply["status"] >= 200 and reply["status"] < 300
	_busy = false
	return taken
