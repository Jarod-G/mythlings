extends GutTest
## E16-1: the Storyteller gear tables load and agree with each other.

const RARITIES: Array[String] = ["common", "rare", "epic", "legendary", "mythic"]
const SLOTS: Array[String] = ["hat", "robe", "cape", "boots", "grimoire"]

var tables: Dictionary


func before_all() -> void:
	var loader := DataLoader.new()
	for table in ["storyteller_gear", "gear_rarities", "gear_stats", "gear_forge",
			"gear_recipes", "gear_recycle", "gear_collection"]:
		tables[table] = loader.load_table(table)
	assert_eq(loader.errors, PackedStringArray(), "load errors")


func test_fifteen_models_three_per_slot() -> void:
	var models: Dictionary = tables["storyteller_gear"]
	assert_eq(models.size(), 15)
	for slot in SLOTS:
		var n := 0
		for id: String in models:
			if models[id]["slot"] == slot:
				n += 1
		assert_eq(n, 3, "models of %s" % slot)


func test_every_slot_has_a_name() -> void:
	for slot in SLOTS:
		assert_ne(tr("gear.slot.%s" % slot), "gear.slot.%s" % slot)


func test_every_model_has_a_main_stat_and_its_words() -> void:
	for id: String in tables["storyteller_gear"]:
		assert_has(tables["gear_stats"], tables["storyteller_gear"][id]["main_stat"], id)
		for key in ["sentence", "best_for"]:
			assert_ne(tr("gear.%s.%s" % [id, key]), "gear.%s.%s" % [id, key])


func test_unique_values_rise_with_rarity() -> void:
	for id: String in tables["storyteller_gear"]:
		var row: Dictionary = tables["storyteller_gear"][id]
		for i in range(1, RARITIES.size()):
			assert_gt(row[RARITIES[i]], row[RARITIES[i - 1]], id)
		assert_gt(row["common"], 0.0, id)


func test_main_stat_per_rarity_matches_the_design() -> void:
	var rarities: Dictionary = tables["gear_rarities"]
	assert_eq(rarities.size(), 5)
	for i in RARITIES.size():
		assert_eq(rarities[RARITIES[i]]["rank"], i)
		assert_almost_eq(rarities[RARITIES[i]]["main_base"], 0.005 * (i + 1), 0.00001)
		assert_eq(rarities[RARITIES[i]]["fusion_count"], 3)
	# Mythic +10 = 2.5 % + 10 x 0.2 % = 4.5 % (milestones come on top).
	assert_almost_eq(rarities["mythic"]["main_base"] + 10 * rarities["mythic"]["forge_step"],
			0.045, 0.00001)


func test_forge_has_ten_rising_levels_and_two_milestones() -> void:
	var forge: Dictionary = tables["gear_forge"]
	assert_eq(forge.size(), 10)
	var milestones: Array[int] = []
	for level in range(1, 11):
		assert_has(forge, str(level))
		if level > 1:
			assert_gt(forge[str(level)]["gold"], forge[str(level - 1)]["gold"])
			assert_gt(forge[str(level)]["cloth"], forge[str(level - 1)]["cloth"])
		if forge[str(level)]["milestone_bonus"] > 0.0:
			milestones.append(level)
	assert_eq(milestones, [5, 10] as Array[int])


func test_every_model_has_a_recipe_and_a_name() -> void:
	for id: String in tables["storyteller_gear"]:
		assert_has(tables["gear_recipes"], id)
		assert_ne(tr("gear.%s.name" % id), "gear.%s.name" % id, id)


func test_recycling_gives_less_than_crafting() -> void:
	var base: Dictionary = tables["gear_recipes"]["scholar_hat"]
	var count := 1
	for r in RARITIES:
		var recycle: Dictionary = tables["gear_recycle"][r]
		assert_lt(recycle["cloth"], base["cloth"] * count, r)
		assert_lt(recycle["mist_thread"], base["mist_thread"] * count, r)
		count *= 3


func test_collection_rewards_cover_every_rarity() -> void:
	for r in RARITIES:
		assert_has(tables["gear_collection"], r)
		assert_ne(tr("gear.rarity.%s" % r), "gear.rarity.%s" % r)
