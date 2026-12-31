extends GutTest
## The cards of the hand-fired ultimates: guide, chain, words and taps.

var _hand: HandUltimates
var _asked: Array = []


func before_each() -> void:
	HandUltimates.guided = true
	_asked = []
	_new_hand()


func after_all() -> void:
	HandUltimates.guided = false


func _new_hand() -> void:
	_hand = add_child_autofree(HandUltimates.new(2.0))
	for uid: String in ["a", "b"]:
		_hand.add_unit(uid, autofree(CombatUnitView.new()))
	_hand.cast_requested.connect(func(uid: String) -> void: _asked.append(uid))


func _tap(uid: String) -> void:
	_hand.get_button(uid).pressed.emit()


func test_only_a_full_gauge_can_be_tapped() -> void:
	_hand.show_ready({"a": true})
	_tap("b")
	assert_eq(_asked, [])
	_tap("a")
	assert_eq(_asked, ["a"])


func test_time_slows_only_while_another_can_follow() -> void:
	_hand.show_ready({"a": true, "b": true})
	assert_eq(_hand.time_scale(), 1.0)
	_tap("a")
	_hand.show_cast("a", 1)
	_hand.show_ready({"b": true})
	assert_eq(_hand.time_scale(), HandUltimates.SLOW)
	assert_eq(_hand.get_line(), tr("ui.trial.quick"))
	_hand.show_ready({})
	assert_eq(_hand.time_scale(), 1.0)


func test_a_monster_of_the_chain_waits_for_its_end() -> void:
	_hand.show_cast("a", 1)
	_hand.show_ready({"a": true})
	_tap("a")
	assert_eq(_asked, [])
	_hand.pass_time(2.0)
	_hand.show_ready({"a": true})
	_tap("a")
	assert_eq(_asked, ["a"])


func test_a_combo_says_its_strength_then_its_damage() -> void:
	_hand.show_cast("a", 1)
	_hand.add_damage(100)
	assert_eq(_hand.get_title(), "")
	_hand.show_cast("b", 2)
	_hand.add_damage(250)
	assert_eq(_hand.get_title(), tr("ui.trial.combo") % 2)
	_hand.pass_time(2.0)
	assert_eq(_hand.get_title(), tr("ui.trial.done") % 2)
	assert_eq(_hand._detail.text, tr("ui.trial.damage") % 350)


func test_the_first_time_stops_the_fight_and_guides() -> void:
	HandUltimates.guided = false
	_new_hand()
	_hand.show_ready({"a": true, "b": true})
	assert_eq(_hand.time_scale(), 0.0)
	assert_eq(_hand.get_line(), tr("ui.trial.guide_first"))
	_tap("a")
	assert_gt(_hand.time_scale(), 0.0, "the ultimate can start")
	_hand.show_cast("a", 1)
	_hand._process(1.0)
	_hand.show_ready({"b": true})
	assert_eq(_hand.time_scale(), 0.0)
	assert_eq(_hand.get_line(), tr("ui.trial.guide_second"))
	_tap("b")
	_hand.show_cast("b", 2)
	_hand._process(2.0)
	assert_true(_hand.get_understood_button().visible)
	_hand.get_understood_button().pressed.emit()
	assert_true(HandUltimates.guided)
	assert_gt(_hand.time_scale(), 0.0)
