class_name ReplayTimeline
extends RefCounted
## Plays a contract C1 combat log forward in time, for the replay scene (E2-1). Display only:
## every shown value (hp, shield, energy) is copied from the event's "after" values, never computed.

## Float tolerance on event times, so 0.7 + 0.1 still reaches an event at t = 0.8.
const TIME_EPSILON := 0.0001

## uid -> {side, row, col, monster_id, level, hp, max_hp, energy, max_energy, shield, alive, statuses}
var units := {}
## Current replay time, in simulated seconds.
var time := 0.0

var _events: Array = []
var _next := 0
var _end := {}


func _init(combat_log: Dictionary) -> void:
	var events: Variant = combat_log.get("events")
	if events is Array:
		_events = events
	for event: Dictionary in _events:
		if event.get("type") == "end":
			_end = event


## Moves the replay `delta` seconds forward and applies the events reached. Returns them in order.
func advance(delta: float) -> Array[Dictionary]:
	time += maxf(delta, 0.0)
	return _apply_until(time)


## Goes on with another log of the same fight, the same up to now.
func continue_with(combat_log: Dictionary) -> void:
	_events = combat_log["events"]
	_end = _events[-1]


## Applies every remaining event at once.
func skip_to_end() -> Array[Dictionary]:
	time = maxf(time, duration())
	return _apply_until(INF)


## The events applied so far, in order.
func applied_events() -> Array:
	return _events.slice(0, _next)


func is_finished() -> bool:
	return _next >= _events.size()


## The C1 `end` event, or `{}` if the log has none.
func end_event() -> Dictionary:
	return _end


## Length of the fight in simulated seconds (`end.t`).
func duration() -> float:
	return float(_end.get("t", 0.0))


func _apply_until(limit: float) -> Array[Dictionary]:
	var applied: Array[Dictionary] = []
	while _next < _events.size() and float(_events[_next].get("t", 0.0)) <= limit + TIME_EPSILON:
		var event: Dictionary = _events[_next]
		_apply(event)
		applied.append(event)
		_next += 1
	return applied


func _apply(event: Dictionary) -> void:
	var type: String = event.get("type", "")
	if type == "spawn":
		_spawn(event)
		return
	if type == "death":
		var dead := _unit(event.get("actor"))
		if not dead.is_empty():
			dead["alive"] = false
			dead["statuses"] = []
		return
	var targets: Array = event.get("targets", [])
	if targets.is_empty():
		return
	var unit := _unit(targets[0])
	if unit.is_empty():
		return
	match type:
		"damage":
			unit["hp"] = int(event["hp"])
			unit["shield"] = int(event["shield"])
		"heal":
			unit["hp"] = int(event["hp"])
		"shield":
			unit["shield"] = int(event["shield"])
		"energy":
			unit["energy"] = int(event["energy"])
		"status":
			var statuses: Array = unit["statuses"]
			if event.get("op") == "apply" and not event["status"] in statuses:
				statuses.append(event["status"])
			elif event.get("op") == "remove":
				statuses.erase(event["status"])


func _spawn(event: Dictionary) -> void:
	var ref: Dictionary = event.get("actor", {})
	units[ref.get("uid", "")] = {
		"side": ref.get("side", ""),
		"row": int(ref.get("row", 0)),
		"col": int(ref.get("col", 0)),
		"monster_id": event.get("monster_id", ""),
		"level": int(event.get("level", 1)),
		"hp": int(event.get("hp", 0)),
		"max_hp": int(event.get("max_hp", 0)),
		"energy": int(event.get("energy", 0)),
		"max_energy": int(event.get("max_energy", 0)),
		"shield": int(event.get("shield", 0)),
		"alive": true,
		"statuses": [],
	}


func _unit(ref: Variant) -> Dictionary:
	if ref is Dictionary:
		return units.get(ref.get("uid", ""), {})
	return {}
