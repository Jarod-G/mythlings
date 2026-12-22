extends GutTest
## #746: who did what, read from the C1 log.

const LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"
const INPUT_PATH := "res://tests/fixtures/combat/c1_example_input.json"


func _unit(summary: Dictionary, uid: String) -> Dictionary:
	return summary["units"].filter(func(unit: Dictionary) -> bool: return unit["uid"] == uid)[0]


func _spawn(uid: String, side: String, hp: int) -> Dictionary:
	return {"type": "spawn", "t": 0.0, "actor": {"uid": uid, "side": side}, "targets": [],
			"monster_id": "ember_fox", "hp": hp}


func _hit(from: Variant, to: String, amount: int, absorbed: int, hp: int) -> Dictionary:
	return {"type": "damage", "t": 1.0, "actor": null if from == null else {"uid": from},
			"targets": [{"uid": to}], "amount": amount, "absorbed": absorbed, "hp": hp}


func test_overkill_is_not_counted_and_the_shield_is() -> void:
	var summary := FightSummary.of({"events": [
		_spawn("p0", "player", 100), _spawn("e0", "enemy", 50),
		_hit("p0", "e0", 30, 10, 30),
		_hit("p0", "e0", 500, 0, 0),
		_hit("e0", "p0", 25, 25, 100),
		{"type": "end", "t": 8.0, "actor": null, "targets": []},
	]})
	var unit := _unit(summary, "p0")
	assert_eq([unit["damage"], unit["taken"], unit["alive"]], [60, 25, 8.0])
	assert_eq(summary["units"].size(), 1, "the player's team only")


func test_damage_without_an_actor_goes_to_other() -> void:
	var summary := FightSummary.of({"events": [
		_spawn("p0", "player", 100), _spawn("e0", "enemy", 50),
		_hit(null, "e0", 20, 0, 30), _hit(null, "p0", 15, 0, 85),
		{"type": "death", "t": 4.0, "actor": {"uid": "p0"}, "targets": []},
		{"type": "end", "t": 9.0, "actor": null, "targets": []},
	]})
	assert_eq(summary["other"], 20)
	assert_eq([_unit(summary, "p0")["taken"], _unit(summary, "p0")["alive"]], [15, 4.0])


func test_the_totals_match_a_real_log() -> void:
	var loader := DataLoader.new()
	var engine := CombatEngine.load_from(loader)
	var input: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(INPUT_PATH))
	for unit: Dictionary in input["teams"]["enemy"]:
		unit["monster_id"] = "ember_fox"
		unit["level"] = 5
	var combat_log := engine.simulate(input)
	assert_false(combat_log.is_empty(), "%s" % [engine.errors])
	var summary := FightSummary.of(combat_log)
	var totals := {"player": 0, "enemy": 0}
	var healed := 0
	var shields := 0
	for event: Dictionary in combat_log["events"]:
		match event["type"]:
			"damage":
				totals[event["targets"][0]["side"]] += int(event["amount"])
			"heal":
				healed += int(event["amount"]) \
						if event["actor"] != null and event["actor"]["side"] == "player" else 0
			"shield":
				shields += int(event["amount"]) \
						if event["actor"] != null and event["actor"]["side"] == "player" else 0
	var dealt: int = summary["other"]
	var taken := 0
	var given := [0, 0]
	for unit: Dictionary in summary["units"]:
		dealt += unit["damage"]
		taken += unit["taken"]
		given[0] += unit["healing"]
		given[1] += unit["shielding"]
	assert_eq(given, [healed, shields])
	# Never more than the hits, overkill left out, and nothing lost on a real fight.
	assert_between(dealt, 1, totals["enemy"])
	assert_between(taken, 0, totals["player"])
	var spawned := 0
	var left := {}
	for event: Dictionary in combat_log["events"]:
		if event["type"] == "spawn" and event["actor"]["side"] == "enemy":
			spawned += int(event["hp"])
			left[event["actor"]["uid"]] = int(event["hp"])
		elif event["type"] in ["damage", "heal"] and left.has(event["targets"][0]["uid"]):
			left[event["targets"][0]["uid"]] = int(event["hp"])
			if event["type"] == "heal":
				spawned += int(event["amount"])
	var absorbed := 0
	for event: Dictionary in combat_log["events"]:
		if event["type"] == "damage" and event["targets"][0]["side"] == "enemy":
			absorbed += int(event["absorbed"])
	var lost: int = spawned
	for uid: String in left:
		lost -= left[uid]
	assert_eq(dealt, lost + absorbed)


## #796: the life the enemies had left.
func test_the_life_left_to_the_enemies() -> void:
	var events := [{"type": "spawn", "actor": {"uid": "e0", "side": "enemy"}, "hp": 100,
			"max_hp": 100}, {"type": "spawn", "actor": {"uid": "e1", "side": "enemy"}, "hp": 100,
			"max_hp": 100}, {"type": "damage", "targets": [{"uid": "e0"}], "hp": 0},
			{"type": "damage", "targets": [{"uid": "e1"}], "hp": 35}]
	assert_eq(FightSummary.enemy_life_left({"events": events}), 18)
	assert_eq(FightSummary.enemy_life_left({"events": []}), 0)

