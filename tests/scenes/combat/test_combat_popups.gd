extends GutTest
## E8-8: skill names and numbers pop over the units, whose size never changes.

const SCENE := "res://scenes/combat/combat_replay.tscn"
const LOG_PATH := "res://tests/fixtures/combat/c1_example_log.json"

var _replay: CombatReplay


func before_each() -> void:
	_replay = load(SCENE).instantiate()
	add_child_autofree(_replay)
	await wait_process_frames(2)
	_replay.setup(JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH)), {}, true)
	_replay.playing = false  # the test moves time itself
	await wait_process_frames(2)


func _play(events: Array[Dictionary]) -> void:
	_replay._show_events(events, true)


func _event(type: String, actor: String, target: String, extra := {}) -> Dictionary:
	var event := {"type": type, "actor": {"uid": actor}, "targets": [{"uid": target}]}
	event.merge(extra)
	return event


func _texts() -> Array:
	return _replay.get_popups().get_popups().map(func(label: Label) -> String: return label.text)


func _size_of(text: String) -> int:
	for label: Label in _replay.get_popups().get_popups():
		if label.text == text:
			return label.get_theme_font_size("font_size")
	return 0


func test_an_ultimate_pops_its_name_bigger_than_an_attack() -> void:
	_play([_event("action", "p0", "e0"),
			_event("ultimate", "p1", "e0", {"skill_id": "ember_fox_ultimate"})])
	assert_eq(_texts(), ["Attaque", "Vague de braises"])
	assert_gt(_size_of("Vague de braises"), _size_of("Attaque"))


func test_a_long_name_stays_on_the_screen() -> void:
	_play([_event("ultimate", "p2", "e0", {"skill_id": "storm_hare_ultimate"})])
	await wait_process_frames(2)
	var label: Label = _replay.get_popups().get_popups()[0]
	assert_lte(label.position.x + label.size.x, _replay.size.x)
	assert_gte(label.size.x, label.get_minimum_size().x)


func test_amounts_pop_with_their_sign() -> void:
	_play([_event("damage", "p0", "e0", {"amount": 12, "cause": "basic"}),
			_event("heal", "p3", "p0", {"amount": 7}),
			_event("shield", "p3", "p1", {"amount": 9}),
			_event("damage", "p0", "e1", {"amount": 0, "cause": "basic"})])
	assert_eq(_texts(), ["-12", "+7", "[9]"])


func test_big_hits_are_bigger() -> void:
	_play([_event("damage", "p0", "e0", {"amount": 1, "cause": "basic"}),
			_event("damage", "p0", "e1", {"amount": 2, "cause": "ultimate"}),
			_event("damage", "p0", "e2", {"amount": 3, "cause": "basic",
					"effectiveness": "advantage"})])
	assert_gt(_size_of("-2"), _size_of("-1"))
	assert_gt(_size_of("-3"), _size_of("-1"))


func test_popups_on_one_unit_do_not_pile_up() -> void:
	var events: Array[Dictionary] = []
	for i in 4:
		events.append(_event("damage", "p0", "e0", {"amount": i + 1}))
	_play(events)
	var places := {}
	for label: Label in _replay.get_popups().get_popups():
		places[label.position] = true
	assert_eq(places.size(), 4)


func test_popups_fade_away_at_the_replay_speed() -> void:
	_replay.cycle_speed()
	_replay.cycle_speed()
	_play([_event("damage", "p0", "e0", {"amount": 5})])
	await wait_seconds(CombatPopups.SECONDS / 4.0 + 0.15)
	assert_eq(_texts(), [])


func test_skip_clears_them() -> void:
	_play([_event("action", "p0", "e0")])
	_replay.skip_to_result()
	assert_eq(_texts(), [])


func test_a_unit_keeps_its_size_whatever_the_text() -> void:
	var view := _replay.get_unit_view("p0")
	var size := view.size
	var bar: Control = view.placeholder.get_node("HpBar")
	var bar_width := bar.size.x
	_play([_event("ultimate", "p0", "e0", {"skill_id": "a_very_long_skill_name_that_never_ends"})])
	view.refresh({"hp": 1, "max_hp": 10, "energy": 0, "max_energy": 100, "shield": 0,
			"alive": true, "statuses": ["stun", "slow", "taunt"]}, false)
	await wait_process_frames(2)
	assert_eq(view.size, size)
	assert_eq(bar.size.x, bar_width)
	assert_eq(bar_width, CombatUnitView.BAR_WIDTH)
