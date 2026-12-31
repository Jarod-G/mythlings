extends GutTest
## Trial of the hand-fired ultimates (Jarod, 30/12): off, nothing changes; on, a full gauge waits
## for a tap, and close ultimates make a chain.

const TEAM := ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]

var engine: CombatEngine


func before_each() -> void:
	engine = CombatEngine.load_from(DataLoader.new())


func _fight() -> Dictionary:
	var teams := {"player": [], "enemy": []}
	for side: String in teams:
		for i in TEAM.size():
			teams[side].append({"monster_id": TEAM[i], "level": 20 if side == "player" else 15,
					"row": int(i / 3.0), "col": i % 3})
	return {"version": 1, "mode": "tower", "seed": 7, "teams": teams}


func _casts(combat_log: Dictionary) -> Array:
	return combat_log["events"].filter(func(event: Dictionary) -> bool:
		return event["type"] == "ultimate" and event["actor"]["side"] == "player")


## uid -> when its gauge is full for the first time.
func _full(combat_log: Dictionary) -> Dictionary:
	var full := {}
	var timeline := ReplayTimeline.new(combat_log)
	while not timeline.is_finished():
		timeline.advance(0.1)
		for uid: String in timeline.units:
			var unit: Dictionary = timeline.units[uid]
			if unit["side"] == "player" and unit["alive"] and not full.has(uid) \
					and unit["energy"] >= unit["max_energy"]:
				full[uid] = timeline.time
	return full


func test_off_the_taps_change_nothing() -> void:
	var before := engine.simulate(_fight())
	engine.casts = {before["events"][0]["actor"]["uid"]: [1.0]}
	assert_eq(engine.simulate(_fight()), before)
	assert_gt(_casts(before).size(), 0)


func test_a_full_gauge_waits_for_the_tap() -> void:
	engine.by_hand = true
	assert_eq(_casts(engine.simulate(_fight())), [])


func test_a_tap_casts_and_leaves_the_past_alone() -> void:
	engine.by_hand = true
	var untouched := engine.simulate(_fight())
	var full := _full(untouched)
	var uid: String = full.keys()[0]
	engine.casts = {uid: [full[uid]]}
	var after := engine.simulate(_fight())
	var casts := _casts(after)
	assert_eq(casts.size(), 1)
	assert_eq(casts[0]["actor"]["uid"], uid)
	assert_almost_eq(float(casts[0]["t"]), float(full[uid]), 0.21)
	var past := func(event: Dictionary) -> bool: return float(event["t"]) <= full[uid]
	assert_eq(after["events"].filter(past), untouched["events"].filter(past))


func test_close_ultimates_chain_and_hit_harder() -> void:
	engine.by_hand = true
	var full := _full(engine.simulate(_fight()))
	assert_gt(full.size(), 1)
	var at: float = maxf(full.values()[0], full.values()[1]) + 0.1
	engine.casts = {full.keys()[0]: [at], full.keys()[1]: [at + 1.0]}
	assert_eq(_casts(engine.simulate(_fight())).map(func(cast: Dictionary) -> int:
		return cast["chain"]), [1, 2])
	engine.casts = {full.keys()[0]: [at], full.keys()[1]: [at + engine.combo_window + 1.0]}
	assert_eq(_casts(engine.simulate(_fight())).map(func(cast: Dictionary) -> int:
		return cast["chain"]), [1, 1])


func test_storm_after_flame_is_a_blast() -> void:
	engine.by_hand = true
	var full := _full(engine.simulate(_fight()))
	assert_true(full.has("p0") and full.has("p4"))
	var at: float = maxf(full["p0"], full["p4"]) + 0.1
	engine.casts = {"p0": [at], "p4": [at + 1.0]}
	assert_true(_casts(engine.simulate(_fight()))[-1].has("blast"))
	engine.casts = {"p4": [at], "p0": [at + 1.0]}
	assert_false(_casts(engine.simulate(_fight()))[-1].has("blast"))
