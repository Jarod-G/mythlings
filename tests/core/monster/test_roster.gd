extends GutTest
## E3-1 / E3-2: the 24 MVP monsters of data/: 4 per element, every lineage and role, the power budget
## with the kit (GDD §7), their French text keys (contract C2 §2.1), and real fights.

const STRINGS_PATH := "res://data/i18n/strings.csv"
## The six prototype monsters of E3-1, which also have a monster-sheet description.
const PROTOTYPES: Array[String] = [
	"ember_fox", "granite_ram", "lantern_wisp", "moss_toad", "storm_hare", "tide_sprite",
]
const MVP_ELEMENTS: Array[String] = ["flame", "tide", "sylve", "rock", "storm", "frost"]
const PER_ELEMENT := 4
const CELLS := [[0, 0], [0, 1], [0, 2], [1, 0], [1, 1]]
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


func test_there_are_24_monsters_4_per_element() -> void:
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(catalog.ids().size(), MVP_ELEMENTS.size() * PER_ELEMENT)
	var counts := {}
	for id in catalog.ids():
		var element: String = catalog.get_def(id).element
		counts[element] = counts.get(element, 0) + 1
	for element in MVP_ELEMENTS:
		assert_eq(counts.get(element, 0), PER_ELEMENT, element)
	for id in PROTOTYPES:
		assert_true(catalog.has(id), "published id %s is kept" % id)


func test_every_lineage_and_role_is_represented() -> void:
	var lineages := {}
	var roles := {}
	for id in catalog.ids():
		lineages[catalog.get_def(id).lineage] = true
		roles[catalog.get_def(id).role] = true
	for lineage in MonsterDef.LINEAGES:
		assert_true(lineages.has(lineage), lineage)
	for role in MonsterDef.ROLES:
		assert_true(roles.has(role), role)


func test_every_monster_is_within_the_power_budget() -> void:
	var kits := loader.load_table("kit_values")
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(kits.size(), catalog.ids().size())
	for id in catalog.ids():
		var total: float = catalog.get_def(id).budget_without_kit(catalog.budget_weights) \
				+ kits[id]["kit_value"]
		assert_between(total, BUDGET * (1.0 - TOLERANCE), BUDGET * (1.0 + TOLERANCE), id)
		assert_gt(kits[id]["kit_value"], 0.0, id)


func test_every_skill_belongs_to_one_monster_and_has_an_effect() -> void:
	var skills := loader.load_table("skills")
	var effects := SkillEffects.new(loader, loader.load_table("skill_effects"), skills)
	assert_eq(skills.size(), catalog.ids().size() * 2)
	for id in catalog.ids():
		var monster := catalog.get_def(id)
		assert_eq(monster.passive_id, id + "_passive")
		assert_eq(monster.ultimate_id, id + "_ultimate")
		assert_gt(effects.rows(monster.ultimate_id, "cast").size(), 0, id)
		assert_gt(effects.rows(monster.passive_id, "start").size()
				+ effects.rows(monster.passive_id, "attack").size(), 0, id)
	assert_eq(loader.errors, PackedStringArray())


func test_every_required_text_key_exists_in_french() -> void:
	var keys: Array[String] = []
	for id: String in Array(catalog.ids()) + loader.load_table("enemies").keys():
		keys.append("monster.%s.name" % id)
	for id in PROTOTYPES:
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


## Simulates a level 1 fight, checks the log against C1 and returns its `end` event.
func _fight(player: Array, enemy: Array) -> Dictionary:
	var engine := CombatEngine.load_from(loader)
	var input := {"version": 1, "mode": "tower", "seed": 11, "teams": {}}
	var teams := {"player": player, "enemy": enemy}
	for side: String in teams:
		input["teams"][side] = []
		for i in 5:
			input["teams"][side].append({"monster_id": teams[side][i], "level": 1,
					"row": CELLS[i][0], "col": CELLS[i][1]})
	var combat_log := engine.simulate(input)
	assert_eq(engine.errors, PackedStringArray())
	assert_eq(CombatLogValidator.new().validate_log(combat_log, input, engine.time_limit),
			PackedStringArray(), "%s vs %s" % [player, enemy])
	return combat_log["events"][-1]


func test_a_fight_between_prototype_teams_ends_by_ko() -> void:
	var end := _fight(["granite_ram", "ember_fox", "storm_hare", "lantern_wisp", "tide_sprite"],
			["granite_ram", "ember_fox", "moss_toad", "lantern_wisp", "tide_sprite"])
	assert_eq(end["reason"], "all_ko", "ended at %s s" % end["t"])


func test_every_monster_fights_with_a_valid_log() -> void:
	var ids := Array(catalog.ids())
	for start in range(0, ids.size(), 5):
		var player: Array = []
		var enemy: Array = []
		for i in 5:
			player.append(ids[(start + i) % ids.size()])
			enemy.append(ids[(start + i + 11) % ids.size()])
		_fight(player, enemy)
