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


func test_only_an_ultimate_pops_its_name() -> void:
	_play([_event("action", "p0", "e0"),
			_event("ultimate", "p1", "e0", {"skill_id": "ember_fox_ultimate"})])
	assert_eq(_texts(), [], "the name is on the ribbon, not loose")
	assert_eq(_replay.get_ultimate_moment().get_ribbon_text("player"), "Vague de braises")


func test_a_long_name_stays_on_the_screen() -> void:
	_play([_event("ultimate", "p2", "e0", {"skill_id": "storm_hare_ultimate"})])
	await wait_process_frames(2)
	var ribbon := _replay.get_ultimate_moment().get_ribbon("player")
	for label: Label in ribbon.find_children("*", "Label", true, false):
		assert_true(ribbon.get_global_rect().encloses(label.get_global_rect()))
	assert_lte(ribbon.get_global_rect().end.x, _replay.get_global_rect().end.x + 0.5)


func test_amounts_pop_with_their_sign() -> void:
	_play([_event("damage", "p0", "e0", {"amount": 12, "cause": "basic"}),
			_event("heal", "p3", "p0", {"amount": 7}),
			_event("shield", "p3", "p1", {"amount": 9}),
			_event("damage", "p0", "e1", {"amount": 0, "cause": "basic"})])
	assert_eq(_texts(), ["-12", "+7", "9"])


func test_big_hits_are_bigger() -> void:
	_play([_event("damage", "p0", "e0", {"amount": 1, "cause": "basic"}),
			_event("damage", "p0", "e1", {"amount": 2, "cause": "ultimate"}),
			_event("damage", "p0", "e2", {"amount": 3, "cause": "basic",
					"effectiveness": "advantage"})])
	assert_gt(_size_of("-2"), _size_of("-1"))
	assert_gt(_size_of("-3"), _size_of("-1"))


func _hit(amount: int, target := "e0", extra := {}) -> Dictionary:
	var data := {"amount": amount, "cause": "basic"}
	data.merge(extra, true)
	return _event("damage", "p0", target, data)


func _overlap() -> bool:
	var labels: Array = _replay.get_popups().get_popups()
	for i in labels.size():
		for j in range(i + 1, labels.size()):
			if labels[i].get_rect().intersects(labels[j].get_rect()):
				return true
	return false


func test_hits_landing_together_show_their_sum() -> void:
	_play([_hit(10), _hit(20)])
	_replay.get_popups().advance(CombatPopups.MERGE_SECONDS - 0.05)
	_play([_hit(5)])
	assert_eq(_texts(), ["-35"])


func test_hits_apart_in_time_stay_apart() -> void:
	_play([_hit(10)])
	_replay.get_popups().advance(CombatPopups.MERGE_SECONDS + 0.05)
	_play([_hit(5)])
	assert_eq(_texts(), ["-10", "-5"])
	assert_false(_overlap())


func test_a_steady_stream_of_hits_gives_several_numbers() -> void:
	var popups := _replay.get_popups()
	var numbers := {}
	for i in 10:
		_play([_hit(10)])
		for label: Label in popups.get_popups():
			numbers[label] = -int(label.text)
		popups.advance(0.2)
	assert_gt(numbers.size(), 1)
	var total := 0
	for amount: int in numbers.values():
		total += amount
	assert_eq(total, 100)


func test_the_merge_window_shrinks_with_the_speed() -> void:
	_replay.cycle_speed()
	_play([_hit(10)])
	_replay.get_popups().advance(CombatPopups.MERGE_SECONDS * 0.7)
	_play([_hit(5)])
	assert_eq(_texts(), ["-10", "-5"])


func test_numbers_on_one_unit_never_overlap_and_are_capped() -> void:
	var popups := _replay.get_popups()
	for i in 5:
		_play([_hit(i + 1), _event("heal", "p3", "e0", {"amount": i + 1})])
		assert_false(_overlap())
		popups.advance(0.05)
		assert_false(_overlap())
		popups.advance(CombatPopups.MERGE_SECONDS)
	_play([_event("shield", "p3", "e0", {"amount": 9}), _hit(7, "e0", {"cause": "ultimate"})])
	popups.advance(CombatPopups.LEAVE_SECONDS)
	assert_lte(_texts().size(), CombatPopups.MAX_ALIVE)


func test_popups_fade_away_at_the_replay_speed() -> void:
	_replay.cycle_speed()
	_play([_event("damage", "p0", "e0", {"amount": 5})])
	await wait_seconds(CombatPopups.SECONDS / 2.0 + 0.15)
	assert_eq(_texts(), [])


func test_skip_clears_them() -> void:
	_play([_hit(3)])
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
	assert_eq(bar_width, CombatUnitView.BAR_WIDTH, "the bars keep their width")


## #843: a light fill over a dark outline, whatever the ground behind.
func test_every_number_is_light_over_a_dark_outline() -> void:
	var popups := CombatPopups.new()
	add_child_autofree(popups)
	for style: int in CombatPopups.Style.values():
		var label := popups.pop_amount("u%d" % style, 10, Vector2(100, 100), style, 1.0)
		var outline := label.get_theme_color("font_outline_color")
		assert_gte((label.get_theme_color("font_color").get_luminance() + 0.05)
				/ (outline.get_luminance() + 0.05), 4.5, str(style))
		assert_lt(outline.get_luminance(), 0.1, str(style))
