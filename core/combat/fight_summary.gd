class_name FightSummary
extends RefCounted
## Who did what in a fight (#746), read from a C1 log alone: per unit of the player's team, the
## damage dealt, the healing and shields given, the damage taken and the time alive. A hit counts
## what it really removed, shield included, never the overkill. Damage on enemies with no actor
## (affix, phase) goes to "other".


## The share of the enemies' life left at the end of the fight, in percent, rounded up: 0 only
## when none is left.
static func enemy_life_left(combat_log: Dictionary) -> int:
	var hp := {}
	var full := {}
	for event: Dictionary in combat_log.get("events", []):
		var targets: Array = event.get("targets", [])
		match event["type"]:
			"spawn":
				if event["actor"]["side"] == "enemy":
					hp[event["actor"]["uid"]] = int(event["hp"])
					full[event["actor"]["uid"]] = int(event["max_hp"])
			"damage", "heal":
				if hp.has(targets[0]["uid"]):
					hp[targets[0]["uid"]] = int(event["hp"])
	var total := 0
	var left := 0
	for uid: String in full:
		total += full[uid]
		left += maxi(hp[uid], 0)
	return ceili(100.0 * left / total) if total > 0 else 0


## `combat_log` is a valid C1 log. Returns {units: [{uid, monster_id, damage, healing, shielding,
## taken, alive}], in uid order, other: int}; `healing` and `shielding` are what the unit gave.
static func of(combat_log: Dictionary) -> Dictionary:
	var units := {}  # uid -> entry, player side only
	var hp := {}  # uid -> HP now, both sides
	var other := 0
	var ended := 0.0
	var dead := {}
	for event: Dictionary in combat_log.get("events", []):
		var actor: Variant = event.get("actor")
		var from: String = "" if actor == null else actor["uid"]
		var targets: Array = event.get("targets", [])
		var to: String = "" if targets.is_empty() else targets[0]["uid"]
		match event["type"]:
			"spawn":
				hp[from] = int(event["hp"])
				if actor["side"] == "player":
					units[from] = {"uid": from, "monster_id": event["monster_id"], "damage": 0,
							"healing": 0, "shielding": 0, "taken": 0, "alive": 0.0}
			"damage":
				var left := int(event["hp"])
				var removed: int = int(event["absorbed"]) + hp[to] - left
				hp[to] = left
				if units.has(to):
					units[to]["taken"] += removed
				elif units.has(from):
					units[from]["damage"] += removed
				elif from == "":
					other += removed
			"heal":
				hp[to] = int(event["hp"])
				if units.has(from):
					units[from]["healing"] += int(event["amount"])
			"shield":
				if units.has(from):
					units[from]["shielding"] += int(event["amount"])
			"death":
				if units.has(from):
					units[from]["alive"] = float(event["t"])
					dead[from] = true
			"end":
				ended = float(event["t"])
	for uid: String in units:
		if not dead.has(uid):
			units[uid]["alive"] = ended
	var uids := units.keys()
	uids.sort()
	return {"units": uids.map(func(uid: String) -> Dictionary: return units[uid]), "other": other}
