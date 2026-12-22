extends GutTest
## E2-1: the combat scene replays a C1 log (fake log, no engine): bars, KO, speeds, skip.

const SCENE := "res://scenes/combat/combat_replay.tscn"
const LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"

var _replay: CombatReplay


func before_each() -> void:
	_replay = load(SCENE).instantiate()
	add_child_autofree(_replay)


func _example_log() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH))


func test_spawn_places_units_on_their_cells() -> void:
	_replay.setup(_example_log(), {"ember_fox": "flame"})
	var fox := _replay.get_unit_view("p0")
	assert_not_null(fox)
	assert_eq(fox.get_parent(), _replay.get_cell("player", 0, 0))
	assert_eq(_replay.get_unit_view("e4").get_parent(), _replay.get_cell("enemy", 1, 2))
	assert_eq(fox.placeholder.element_id, "flame")
	assert_eq(fox.placeholder.get_hp_percent(), 100.0)


func test_bars_follow_damage_shield_energy() -> void:
	_replay.setup(_example_log())
	_replay.step(1.2)
	var ram := _replay.get_unit_view("p1")
	assert_eq(ram.placeholder.get_hp_percent(), 100.0)
	assert_eq(ram.get_shield_percent(), 10.0, "40 shield on 400 max HP")
	assert_eq(ram.placeholder.get_energy_percent(), 10.0)
	_replay.step(0.8)
	assert_almost_eq(_replay.get_unit_view("p0").placeholder.get_hp_percent(), 280.0 / 3.0, 0.01, "heal")


func test_death_removes_the_monster() -> void:
	_replay.setup(_example_log())
	_replay.step(0.8)
	assert_false(_replay.get_unit_view("e3").is_alive())
	assert_true(_replay.get_unit_view("e0").is_alive())


func test_status_is_shown_then_cleared() -> void:
	_replay.setup(_example_log())
	_replay.step(2.6)
	assert_eq(_replay.get_unit_view("e4").get_statuses(), ["stun"])
	# The moment of the ultimate slows the clock until it ends.
	_replay.get_ultimate_moment().step(UltimateMoment.LENGTH)
	_replay.step(0.3)
	assert_eq(_replay.get_unit_view("e4").get_statuses(), [])


func test_speed_cycles_x1_x2_x3() -> void:
	_replay.setup(_example_log())
	assert_eq(_replay.speed, 1)
	_replay.cycle_speed()
	assert_eq(_replay.speed, 2)
	_replay.cycle_speed()
	assert_eq(_replay.speed, 3)
	_replay.cycle_speed()
	assert_eq(_replay.speed, 1)


func test_speed_scales_playback() -> void:
	_replay.setup(_example_log())
	_replay.cycle_speed()
	_replay.step(0.4)  # x2: 0.8 s of fight
	assert_false(_replay.get_unit_view("e3").is_alive())


func test_skip_is_hidden_unless_allowed() -> void:
	_replay.setup(_example_log())
	assert_false(_replay.get_skip_button().visible)
	_replay.setup(_example_log(), {}, true)
	assert_true(_replay.get_skip_button().visible)


func test_skip_jumps_to_result_and_emits_finished() -> void:
	watch_signals(_replay)
	_replay.setup(_example_log(), {}, true)
	_replay.skip_to_result()
	for uid in ["e0", "e1", "e2", "e3", "e4"]:
		assert_false(_replay.get_unit_view(uid).is_alive(), uid)
	assert_signal_emitted(_replay, "finished")
	var end: Dictionary = get_signal_parameters(_replay, "finished")[0]
	assert_eq(end["winner"], "player")


func test_finished_is_emitted_once_at_the_end() -> void:
	watch_signals(_replay)
	_replay.setup(_example_log())
	_replay.step(2.9)
	assert_signal_not_emitted(_replay, "finished")
	_replay.step(0.2)
	_replay.step(1.0)
	assert_signal_emit_count(_replay, "finished", 1)


func test_texts_come_from_the_translation_file() -> void:
	_replay.setup(_example_log(), {}, true)
	assert_eq(_replay.get_skip_button().text, "Passer")
	_replay.skip_to_result()
	assert_eq(_replay.get_node("%ResultLabel").text, "Victoire !")
	_replay.setup(_example_log())
	_replay.step(2.6)
	assert_eq(tr("ui.combat.status.stun"), "Étourdi")
