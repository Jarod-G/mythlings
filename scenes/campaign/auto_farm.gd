class_name AutoFarm
extends RefCounted
## The auto mode of a won campaign level (E10-50): after each win, the same level again with the same
## team and orders. This only counts runs and sums gains and says when to stop; every fight is a
## normal one, played by the usual path, so gains, quests and the Thread of Fate follow the same
## rules. After `per_touch` fights without a touch it pauses until the player goes on (#1021).
## Display flow; the number comes from `economy.csv`.

const DEFEAT := "defeat"
const CAPTURE := "capture"
const PLAYER := "player"
const PER_TOUCH_ID := "auto_fights_per_touch"
## The currencies the counter shows.
const SHOWN: Array[String] = ["gold", "souls", "cloth"]

## Holds the screen on for the whole run: a phone asleep stops it (#672). Replaced in tests.
var keep_on: Callable = DisplayServer.screen_set_keep_on
## Fights played for one touch of the player.
var per_touch := int(DataLoader.new().load_table("economy")[PER_TOUCH_ID]["value"])

var _level := ""
var _team: Array[Dictionary] = []
var _runs := 0
var _gains := {}  # currency id -> amount
var _reason := ""
var _on := false
var _limit := 0  # the run pauses when `_runs` reaches it
var _paused := false
var _held := false  # the screen is held on


## Starts a run on `level_id` with `team`.
func begin(level_id: String, team: Array[Dictionary]) -> void:
	_level = level_id
	_team = team.duplicate(true)
	_runs = 0
	_gains = {}
	_reason = ""
	_on = true
	_limit = per_touch
	_paused = false
	_hold(true)


## Puts it out; `reason` is why (PLAYER when the player chose to).
func stop(reason := PLAYER) -> void:
	if _on:
		_reason = reason
		if _held:
			_hold(false)
	_on = false


## Takes back a run the player put out, with its count and gains.
func resume() -> void:
	if not _on and _reason == PLAYER:
		_reason = ""
		_on = true
		if not _paused:
			_hold(true)


## Lets the screen sleep once the pause is on show: true the first time of each pause.
func rest() -> bool:
	if not is_paused() or not _held:
		return false
	_hold(false)
	return true


## The player's "Continuer": `per_touch` more fights, added to the same counts.
func go_on() -> void:
	if not is_paused():
		return
	_paused = false
	_limit += per_touch
	_hold(true)


## Counts a finished fight from the entries `RewardSummary.of` made. Returns "" to go on, else the
## reason to stop (DEFEAT, CAPTURE of a new monster); the fight is counted either way.
func record(entries: Array, won: bool) -> String:
	if not _on or _paused:
		return ""
	_runs += 1
	for entry: Dictionary in entries:
		if entry["kind"] == "currency":
			_gains[entry["id"]] = _gains.get(entry["id"], 0) + entry["amount"]
	if not won:
		stop(DEFEAT)
	elif entries.any(func(entry: Dictionary) -> bool:
			return entry["kind"] == "capture" and entry.get("new", false)):
		stop(CAPTURE)
	elif _runs >= _limit:
		_paused = true
	return _reason if not _on else ""


func is_on() -> bool:
	return _on


## Waiting for a touch: no new fight until `go_on`.
func is_paused() -> bool:
	return _on and _paused


## The fight number at which the run pauses.
func get_limit() -> int:
	return _limit


func get_level() -> String:
	return _level


func get_team() -> Array[Dictionary]:
	return _team


## Fights counted so far.
func get_runs() -> int:
	return _runs


## Why it stopped, "" while it goes on or before any run.
func get_reason() -> String:
	return _reason


func get_gain(currency: String) -> int:
	return _gains.get(currency, 0)


## "Or 120 · Âmes 300" for the currencies of SHOWN gained so far.
func gains_text() -> String:
	var parts := PackedStringArray()
	for currency in SHOWN:
		if get_gain(currency) > 0:
			parts.append("%s %d" % [tr_title(currency), get_gain(currency)])
	return " · ".join(parts)


func _hold(on: bool) -> void:
	_held = on
	keep_on.call(on)


func tr_title(currency: String) -> String:
	return TranslationServer.translate(Glossary.title_key(currency))
