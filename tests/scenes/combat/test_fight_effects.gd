extends GutTest
## E10-20b: effects per element, the shake, and the flash limit for photosensitive players.

const SCENE := "res://scenes/combat/combat_replay.tscn"
const LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"
const ELEMENTS := {"ember_fox": "flame", "granite_ram": "rock", "tide_sprite": "tide",
		"storm_hare": "storm", "lantern_wisp": "sylve"}

var _replay: CombatReplay
var _now := 0
var _motion_path := ""


func before_each() -> void:
	_motion_path = Motion.path
	Motion.path = "user://test_effects_motion.cfg"
	Motion.set_reduced(false)
	_now = 10000
	_replay = load(SCENE).instantiate()
	add_child_autofree(_replay)
	_replay.get_flash_budget().clock = func() -> int: return _now
	_replay.setup(JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH)), ELEMENTS, true)
	_replay.playing = false
	await wait_process_frames(2)


func after_each() -> void:
	DirAccess.remove_absolute(Motion.path)
	Motion.path = _motion_path
	Motion.load_setting()


func _play(type: String, actor: String, target: String, extra := {}) -> void:
	var event := {"type": type, "actor": {"uid": actor}, "targets": [{"uid": target}]}
	event.merge(extra)
	var events: Array[Dictionary] = [event]
	_replay._show_events(events, true)


func _kinds() -> Array:
	return _replay.get_effects().get_effects().map(func(effect: Dictionary) -> int:
		return effect["kind"])


func test_at_most_three_flashes_start_within_a_second() -> void:
	var budget := FlashBudget.new()
	budget.clock = func() -> int: return _now
	for i in 3:
		assert_true(budget.allow(), "flash %d" % i)
		_now += 200
	assert_false(budget.allow(), "a fourth within the second")
	_now = 10999
	assert_false(budget.allow())
	_now = 11000
	assert_true(budget.allow())


func test_hits_at_the_same_instant_are_one_flash() -> void:
	var budget := FlashBudget.new()
	budget.clock = func() -> int: return _now
	for i in 10:
		assert_true(budget.allow())
	_now += 100
	assert_true(budget.allow())
	_now += 100
	assert_true(budget.allow())
	_now += 100
	assert_false(budget.allow())


func test_delayed_flashes_count_when_they_show() -> void:
	var budget := FlashBudget.new()
	budget.clock = func() -> int: return _now
	assert_true(budget.allow(0.9))
	assert_true(budget.allow(0.3))
	assert_true(budget.allow(0.6))
	assert_false(budget.allow(), "four starts between 0 and 0.9 s")
	assert_true(budget.allow(1.5))


func test_many_hits_in_a_row_flash_three_times_at_most() -> void:
	var flashed := 0
	for uid in ["e0", "e1", "e2", "e4", "p0", "p1"]:
		_play("damage", "p0", uid, {"amount": 1})
		var view := _replay.get_unit_view(uid)
		if view.get_effects().flash > 0.0:
			flashed += 1
		assert_true(view.get_motion().is_moving(), "%s still shakes" % uid)
		_now += 100
	assert_eq(flashed, FlashBudget.MAX_FLASHES)


func test_the_hit_flash_is_never_fully_white() -> void:
	assert_lt(CombatUnitView.HIT_FLASH_STRENGTH, 0.8)


func test_an_attack_leaves_a_trail_and_an_impact_in_its_element() -> void:
	_play("action", "p0", "e0")
	_play("damage", "p0", "e0", {"amount": 1, "cause": "basic"})
	assert_eq(_kinds(), [FightEffects.Kind.TRAIL, FightEffects.Kind.IMPACT])
	for effect in _replay.get_effects().get_effects():
		assert_eq(effect["element"], "flame")
	_replay.get_effects().step(1.0)
	assert_eq(_kinds(), [])


func test_each_element_has_its_own_particles_without_saturated_red() -> void:
	var shapes := []
	for element: String in UiPalette.ELEMENTS:
		var style: Dictionary = FightEffects.STYLES[element]
		assert_does_not_have(shapes, style["shape"], element)
		shapes.append(style["shape"])
		var color: Color = style["color"]
		assert_false(color.r / (color.r + color.g + color.b) >= 0.8, "%s is a red" % element)


func test_an_ultimate_gathers_power_and_darkens_only_around_its_caster() -> void:
	_play("ultimate", "p0", "e0", {"skill_id": "ember_burst"})
	assert_eq(_kinds(), [FightEffects.Kind.CHARGE])
	assert_true(_replay.get_effects().is_dimming())
	assert_lt(FightEffects.DIM_RADIUS + FightEffects.DIM_WIDTH / 2.0, 100.0, "not the screen")
	_play("ultimate", "p1", "e0", {"skill_id": "ember_burst"})
	var dimmed := _replay.get_effects().get_effects().filter(func(effect: Dictionary) -> bool:
		return effect["dim"])
	assert_eq(dimmed.size(), 1, "one darkening at a time")


func test_a_big_hit_and_a_ko_shake_the_grids_a_small_hit_does_not() -> void:
	var effects := _replay.get_effects()
	_play("damage", "p0", "e0", {"amount": 1})
	assert_false(effects.is_shaking())
	_play("damage", "p0", "e0", {"amount": 30})
	assert_true(effects.is_shaking())
	effects.step(0.05)
	var grid: Control = effects.shaken[0]
	assert_ne(grid.offset_transform_position.x, 0.0)
	assert_lte(absf(grid.offset_transform_position.x), FightEffects.SHAKE_PIXELS)
	effects.step(1.0)
	assert_eq(grid.offset_transform_position, Vector2.ZERO)
	var death: Array[Dictionary] = [{"type": "death", "actor": {"uid": "e0"}, "targets": []}]
	_replay._show_events(death, true)
	assert_true(effects.is_shaking())
	assert_has(_kinds(), FightEffects.Kind.KNOCKOUT)


func test_skipping_clears_the_effects() -> void:
	_play("damage", "p0", "e0", {"amount": 30})
	_replay.skip_to_result()
	assert_eq(_kinds(), [])
	assert_false(_replay.get_effects().is_shaking())
	assert_eq(_replay.get_effects().shaken[0].offset_transform_position, Vector2.ZERO)


func test_a_crowded_fight_keeps_a_limit_of_effects() -> void:
	for i in FightEffects.MAX_ALIVE * 2:
		_play("damage", "p0", "e0", {"amount": 1})
	assert_eq(_kinds().size(), FightEffects.MAX_ALIVE)


func test_reduce_motion_turns_shake_flashes_and_particles_off() -> void:
	Motion.set_reduced(true)
	_play("action", "p0", "e0")
	_play("ultimate", "p0", "e0", {"skill_id": "ember_burst"})
	_play("damage", "p0", "e0", {"amount": 30})
	_play("heal", "p3", "p1", {"amount": 5})
	assert_eq(_kinds(), [])
	assert_false(_replay.get_effects().is_shaking())
	assert_eq(_replay.get_unit_view("e0").get_effects().flash, 0.0)
	assert_eq(_replay.get_unit_view("p0").placeholder.modulate, Color.WHITE)
	await wait_seconds(UnitMotion.CUE_SECONDS / 3.0)
	assert_eq(_replay.get_unit_view("p1").placeholder.get_node("Body").modulate, Color.WHITE)
