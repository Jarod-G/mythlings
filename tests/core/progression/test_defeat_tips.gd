extends GutTest
## E10: the power gap and the tips of the defeat result.

const NOW := 1796083200

var _tips: DefeatTips
var _campaign: Campaign
var _state: PlayerState


func before_all() -> void:
	_tips = DefeatTips.load_from(DataLoader.new())
	_campaign = Campaign.load_from(DataLoader.new())


func before_each() -> void:
	_state = PlayerState.new_game(NOW)
	_own("ember_fox", 1)
	_state.set_team([{"monster_id": "ember_fox", "row": 0, "col": 0}], NOW)


func _own(id: String, level: int) -> void:
	var data := _state.to_dict()
	data["monsters"][id] = {"level": level, "stars": 0, "relics": [null, null],
			"talents": [null, null, null], "obtained_at": NOW}
	_state = PlayerState.from_dict(data)


func _fight_input() -> Dictionary:
	return _campaign.combat_input("dunes_01", _state, 1)


func _of(kind: String) -> Dictionary:
	for tip: Dictionary in _tips.tips(_state, _fight_input()):
		if tip["kind"] == kind:
			return tip
	return {}


func test_power_compares_the_team_with_the_enemies() -> void:
	var weak := _tips.power(_state, _fight_input())
	assert_gt(weak["team"], 0)
	assert_gt(weak["recommended"], 0)
	_own("ember_fox", 20)
	var strong := _tips.power(_state, _fight_input())
	assert_gt(strong["team"], weak["team"])
	assert_eq(strong["recommended"], weak["recommended"])


func test_no_level_tip_without_souls() -> void:
	assert_eq(_of(DefeatTips.LEVEL), {})


func test_the_level_tip_names_a_monster_that_can_level() -> void:
	_state.add_currency("souls", 100000, NOW)
	_state.add_currency("gold", 100000, NOW)
	assert_eq(_of(DefeatTips.LEVEL),
			{"kind": DefeatTips.LEVEL, "monster_id": "ember_fox", "level": 2})


func test_the_craft_tip_needs_the_materials() -> void:
	assert_eq(_of(DefeatTips.CRAFT), {})
	for currency: String in ["gold", "cloth", "mist_thread"]:
		_state.add_currency(currency, 100000, NOW)
	assert_true(_of(DefeatTips.CRAFT).has("model"))
	assert_eq(_state.get_gear(), [], "looking crafts nothing")


func test_the_element_tip_picks_a_counter_left_out() -> void:
	assert_eq(_of(DefeatTips.ELEMENT), {})
	_own("tide_sprite", 1)
	assert_eq(_of(DefeatTips.ELEMENT),
			{"kind": DefeatTips.ELEMENT, "monster_id": "tide_sprite", "element": "tide"})


## #796: with nothing to buy, a defeat still gives two tips.
func test_a_defeat_always_gives_two_tips() -> void:
	var kinds := _tips.tips(_state, _fight_input()).map(
			func(tip: Dictionary) -> String: return tip["kind"])
	assert_eq(kinds.size(), 2)
	assert_has(kinds, DefeatTips.TRAIN)
