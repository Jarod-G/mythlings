extends GutTest
## #872: who visits the camp.

const DAY := 20000

var _loader := DataLoader.new()
var _campaign := Campaign.load_from(_loader)
var _rules := CampVisitor.load_from(_loader, _campaign)


func _day(number: int) -> String:
	return Time.get_date_string_from_unix_time(number * 86400)


## A new game owning `ids`.
func _owning(ids: Array) -> PlayerState:
	var data := PlayerState.new_game(0).to_dict()
	for id: String in ids:
		data["monsters"][id] = {"level": 1, "stars": 0, "relics": [null, null],
				"talents": [null, null, null], "obtained_at": 0}
	return PlayerState.from_dict(data)


## The first day with a visit for `state`, as a record.
func _visit_day(state: PlayerState) -> String:
	for number in range(DAY, DAY + 60):
		if _rules.pick(_day(number), "p", state) != "":
			return _day(number)
	return ""


func test_same_day_and_player_same_visitor() -> void:
	var state := PlayerState.new_game(0)
	var day := _visit_day(state)
	assert_ne(day, "")
	assert_eq(_rules.pick(day, "p", state), _rules.pick(day, "p", state))


func test_about_one_day_in_three() -> void:
	var state := PlayerState.new_game(0)
	var visits := 0
	for number in range(DAY, DAY + 600):
		if _rules.pick(_day(number), "p", state) != "":
			visits += 1
	assert_between(visits, 150, 250)


func test_never_owned_and_never_from_a_region_not_open() -> void:
	var state := PlayerState.new_game(0)
	var all := _rules.candidates(state)
	assert_false(all.is_empty())
	var open_region: String = _campaign.regions()[0]
	for id: String in all:
		assert_eq(all[id], open_region, id)
	var owned: String = all.keys()[0]
	assert_false(_rules.candidates(_owning([owned])).has(owned))


func test_nobody_when_none_is_left() -> void:
	var state := _owning(_rules.candidates(PlayerState.new_game(0)).keys())
	for number in range(DAY, DAY + 30):
		assert_eq(_rules.pick(_day(number), "p", state), "")


func test_a_catch_says_thanks_once_and_brings_nobody_else() -> void:
	var state := PlayerState.new_game(0)
	var day := _visit_day(state)
	var record := {}
	var visit := _rules.visit(day, "p", state, record)
	assert_true(visit.has("id") and visit.has("region"))
	state = _owning([visit["id"]])
	assert_eq(_rules.visit(day, "p", state, record), {"thanks": visit["id"]})
	assert_eq(_rules.visit(day, "p", state, record), {})


func test_every_monster_that_can_come_has_a_hint_without_its_name() -> void:
	var hints := 0
	for level_id in _campaign.level_ids():
		for id: String in _campaign.level(level_id)["captures"]:
			var key := "ui.visitor.hint.%s" % id
			var hint := tr(key)
			assert_ne(hint, key, id)
			assert_false(hint.to_lower().contains(tr("monster.%s.name" % id).to_lower()), id)
			hints += 1
	assert_gt(hints, 0)
