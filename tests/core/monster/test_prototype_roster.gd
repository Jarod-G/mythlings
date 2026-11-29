extends GutTest
## E3-1: the 6 prototype monsters of data/: every role, the power budget with the kit (GDD §7), a
## type advantage among them, their French text keys (contract C2 §2.1), and real fights.

const STRINGS_PATH := "res://data/i18n/strings.csv"
const ROSTER: Array[String] = [
	"ember_fox", "granite_ram", "lantern_wisp", "moss_toad", "storm_hare", "tide_sprite",
]
const BUDGET := 1000.0
const TOLERANCE := 0.03

var loader: DataLoader
var catalog: MonsterCatalog


func before_each() -> void:
	loader = DataLoader.new()
	catalog = MonsterCatalog.load_from(loader)


func _strings() -> Dictionary:
	var texts := {}
	var file := FileAccess.open(STRINGS_PATH, FileAccess.READ)
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() >= 2:
			assert_false(texts.has(line[0]), "duplicate key %s" % line[0])
			texts[line[0]] = line[1]
	return texts


func test_the_roster_is_the_6_prototype_monsters() -> void:
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(Array(catalog.ids()), Array(ROSTER))


func test_every_role_is_represented() -> void:
	var roles := {}
	for id in ROSTER:
		roles[catalog.get_def(id).role] = true
	for role in MonsterDef.ROLES:
		assert_true(roles.has(role), role)


func test_every_monster_is_within_the_power_budget() -> void:
	var kits := loader.load_table("kit_values")
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(kits.size(), ROSTER.size())
	for id in ROSTER:
		var total: float = catalog.get_def(id).budget_without_kit(catalog.budget_weights) \
				+ kits[id]["kit_value"]
		assert_between(total, BUDGET * (1.0 - TOLERANCE), BUDGET * (1.0 + TOLERANCE), id)


func test_there_is_a_type_advantage_inside_the_roster() -> void:
	var types := TypeChart.new(loader, loader.load_table("balance"))
	var advantages := 0
	for a in ROSTER:
		for b in ROSTER:
			if types.relation(catalog.get_def(a).element, catalog.get_def(b).element) == "advantage":
				advantages += 1
	assert_gt(advantages, 0)


func test_every_skill_belongs_to_one_monster_and_follows_the_id_convention() -> void:
	var skills := loader.load_table("skills")
	assert_eq(skills.size(), ROSTER.size() * 2)
	for id in ROSTER:
		assert_eq(catalog.get_def(id).passive_id, id + "_passive")
		assert_eq(catalog.get_def(id).ultimate_id, id + "_ultimate")


func test_every_required_text_key_exists_in_french() -> void:
	var keys: Array[String] = []
	for id: String in ROSTER + loader.load_table("enemies").keys():
		keys.append("monster.%s.name" % id)
	for id in ROSTER:
		keys.append("monster.%s.description" % id)
	for id: String in loader.load_table("skills"):
		keys.append("skill.%s.name" % id)
		keys.append("skill.%s.description" % id)
	for group: Array in [["element", MonsterDef.ELEMENTS], ["rarity", MonsterDef.RARITIES],
			["lineage", MonsterDef.LINEAGES], ["role", MonsterDef.ROLES]]:
		for id: String in group[1]:
			keys.append("%s.%s.name" % [group[0], id])
	var texts := _strings()
	for key in keys:
		assert_false(texts.get(key, "").is_empty(), key)


func test_a_fight_between_prototype_teams_ends_by_ko() -> void:
	var engine := CombatEngine.load_from(loader)
	var cells := [[0, 0], [0, 1], [0, 2], [1, 0], [1, 1]]
	var teams := {
		"player": ["granite_ram", "ember_fox", "storm_hare", "lantern_wisp", "tide_sprite"],
		"enemy": ["granite_ram", "ember_fox", "moss_toad", "lantern_wisp", "tide_sprite"],
	}
	var input := {"version": 1, "mode": "tower", "seed": 11, "teams": {}}
	for side: String in teams:
		input["teams"][side] = []
		for i in 5:
			input["teams"][side].append({"monster_id": teams[side][i], "level": 1,
					"row": cells[i][0], "col": cells[i][1]})
	var combat_log := engine.simulate(input)
	assert_eq(engine.errors, PackedStringArray())
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, engine.time_limit),
			PackedStringArray())
	var end: Dictionary = combat_log["events"][-1]
	assert_eq(end["reason"], "all_ko", "ended at %s s" % end["t"])
