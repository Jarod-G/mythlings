extends GutTest
## E10-22: the numbers of the skill cards come from the skill data.

var _info: SkillInfo


func before_all() -> void:
	_info = SkillInfo.load_from(DataLoader.new())


func test_an_ultimate_gives_its_cost_target_and_damage() -> void:
	var skill := _info.describe("ember_fox_ultimate")
	assert_eq(skill["kind"], SkillInfo.ULTIMATE)
	assert_eq(skill["energy"], 100)
	assert_eq([skill["side"], skill["shape"]], ["enemy", "line"])
	assert_eq(skill["effects"], [{"type": "damage", "amount": 150.0, "trigger": "cast"}])


func test_statuses_give_seconds_and_drains_points() -> void:
	var effects: Array = _info.describe("moss_toad_ultimate")["effects"]
	assert_eq(effects[1], {"type": "stun", "amount": 2.0, "trigger": "cast"})
	assert_eq(_info.describe("moss_toad_passive")["effects"][0]["amount"], 5.0)


func test_a_passive_costs_nothing_and_keeps_its_trigger() -> void:
	var skill := _info.describe("ember_fox_passive")
	assert_eq(skill["energy"], 0)
	assert_eq(skill["effects"][0]["trigger"], "start")


func test_every_monster_skill_is_described() -> void:
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	for id in catalog.ids():
		for skill_id: String in [catalog.get_def(id).passive_id,
				catalog.get_def(id).ultimate_id]:
			assert_gt(_info.describe(skill_id).get("effects", []).size(), 0, skill_id)
	assert_eq(_info.describe("nothing"), {})
