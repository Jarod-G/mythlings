extends GutTest
## The aura of a complete set (E16 Conteur polish): the lowest rarity of the five items.

var _rules: StorytellerGear


func before_all() -> void:
	_rules = StorytellerGear.load_from(DataLoader.new())


func _worn(rarities: Array) -> Dictionary:
	var equipped := {}
	for i in PlayerState.GEAR_SLOTS.size():
		equipped[PlayerState.GEAR_SLOTS[i]] = null if rarities[i] == "" \
				else "model:%s:0" % rarities[i]
	return equipped


func test_no_aura_with_an_empty_slot() -> void:
	assert_eq(_rules.aura_rarity(_worn(["epic", "epic", "epic", "epic", ""])), "")
	assert_eq(_rules.aura_rarity({}), "")


func test_no_aura_when_the_lowest_is_common() -> void:
	assert_eq(_rules.aura_rarity(_worn(["mythic", "mythic", "common", "mythic", "mythic"])), "")
	assert_eq(_rules.aura_rarity(_worn(["common", "common", "common", "common", "common"])), "")


func test_the_lowest_rarity_gives_the_colour() -> void:
	assert_eq(_rules.aura_rarity(_worn(["rare", "epic", "mythic", "rare", "legendary"])), "rare")
	assert_eq(_rules.aura_rarity(_worn(["epic", "legendary", "epic", "mythic", "epic"])), "epic")
	assert_eq(_rules.aura_rarity(_worn(["legendary", "mythic", "legendary", "mythic", "legendary"])),
			"legendary")
	assert_eq(_rules.aura_rarity(_worn(["mythic", "mythic", "mythic", "mythic", "mythic"])), "mythic")


func test_a_malformed_item_gives_no_aura() -> void:
	var equipped := _worn(["rare", "rare", "rare", "rare", "rare"])
	equipped["hat"] = "broken"
	assert_eq(_rules.aura_rarity(equipped), "")
