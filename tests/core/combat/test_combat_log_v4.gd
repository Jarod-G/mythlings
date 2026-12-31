extends GutTest
## Contract C1 version 4: the `affix` input key of a boss fight, the `phase` event and the
## `affix` / `phase` causes.

var engine: CombatEngine
var validator := CombatLogValidator.new()


func before_all() -> void:
	engine = CombatEngine.load_from(DataLoader.new())


## A version `version` boss fight against the Titan.
func _boss_fight(version: int, extra := {}) -> Dictionary:
	var player := []
	for spec: Array in [["ember_fox", 0, 0], ["granite_ram", 0, 1], ["reef_hippocamp", 0, 2],
			["moss_toad", 1, 0], ["tupilaq", 1, 1]]:
		player.append({"monster_id": spec[0], "level": 10, "row": spec[1], "col": spec[2]})
	var input := {"version": version, "mode": "boss", "seed": 1, "teams": {"player": player,
			"enemy": [{"monster_id": "cinder_titan", "source": "enemies", "level": 50, "row": 0,
					"col": 1}]}}
	input.merge(extra, true)
	return input


## The log of `input` with `event` inserted just before its end.
func _with_event(input: Dictionary, event: Dictionary) -> PackedStringArray:
	var combat_log := engine.simulate(input)
	var events: Array = combat_log["events"]
	event["t"] = events[-1]["t"]
	events.insert(events.size() - 1, event)
	return validator.validate_log(combat_log, input, engine.time_limit)


func _phase(number: Variant, actor := {"uid": "e0", "side": "enemy", "row": 0, "col": 1}) -> Dictionary:
	return {"type": "phase", "actor": actor, "targets": [], "phase": number}


func test_an_affix_needs_version_4_and_boss_mode() -> void:
	assert_eq(validator.validate_input(_boss_fight(4, {"affix": "thick_mist"})),
			PackedStringArray())
	assert_eq(validator.validate_input(_boss_fight(4)), PackedStringArray())
	for bad: Dictionary in [_boss_fight(3, {"affix": "thick_mist"}),
			_boss_fight(4, {"affix": ""}), _boss_fight(4, {"affix": 2}),
			_boss_fight(4, {"affix": "thick_mist", "mode": "tower"})]:
		assert_gt(validator.validate_input(bad).size(), 0, str(bad.get("affix")))
	assert_gt(validator.validate_input(_boss_fight(99)).size(), 0)


func test_a_phase_event_is_accepted_in_version_4() -> void:
	assert_eq(_with_event(_boss_fight(4), _phase(2)), PackedStringArray())


func test_bad_phase_events_are_refused() -> void:
	assert_gt(_with_event(_boss_fight(3), _phase(2)).size(), 0, "version 3")
	for number: Variant in [1, 4, "2"]:
		assert_gt(_with_event(_boss_fight(4), _phase(number)).size(), 0, str(number))
	assert_gt(_with_event(_boss_fight(4), _phase(3)).size(), 0, "phase 2 skipped")
	assert_gt(_with_event(_boss_fight(4),
			_phase(2, {"uid": "p0", "side": "player", "row": 0, "col": 0})).size(), 0, "player")


func test_affix_and_phase_are_causes() -> void:
	for cause: String in ["affix", "phase"]:
		assert_has(CombatLogValidator.CAUSES, cause)
		assert_has(CombatLogValidator.ENERGY_REASONS, cause)
