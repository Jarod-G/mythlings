extends GutTest
## E1-1: monster definitions built from monsters.csv (contract C2), combat state kept apart,
## budget without kit, and errors reported in DataLoader.errors without crashing.

const FIXTURES := "res://tests/fixtures/monsters/"

var loader: DataLoader


func before_each() -> void:
	loader = DataLoader.new()


func _catalog(monsters_file := "monsters.csv", balance_file := "balance.csv") -> MonsterCatalog:
	var monsters := loader.parse_file(FIXTURES + monsters_file, DataLoader.SCHEMAS["monsters"])
	var skills := loader.parse_file(FIXTURES + "skills.csv", DataLoader.SCHEMAS["skills"])
	var balance := loader.parse_file(FIXTURES + balance_file, DataLoader.SCHEMAS["balance"])
	return MonsterCatalog.new(loader, monsters, skills, balance)


# --- definition ----------------------------------------------------------------

func test_definition_exposes_the_c2_columns() -> void:
	var fox := _catalog().get_def("ember_fox")
	assert_not_null(fox)
	assert_eq(fox.id, "ember_fox")
	assert_eq(fox.element, "flame")
	assert_eq(fox.rarity, "common")
	assert_eq(fox.lineage, "totem_beast")
	assert_eq(fox.role, "blade")
	assert_eq([fox.hp, fox.atk, fox.def, fox.spd], [3000, 250, 120, 105])
	assert_eq(fox.passive_id, "ember_fox_passive")
	assert_eq(fox.ultimate_id, "ember_fox_ultimate")
	assert_eq(loader.errors, PackedStringArray())


func test_catalog_lists_ids_sorted() -> void:
	var catalog := _catalog()
	assert_eq(catalog.ids(), PackedStringArray(["ember_fox", "granite_ram"]))
	assert_true(catalog.has("granite_ram"))
	assert_false(catalog.has("nope"))


func test_budget_without_kit_uses_the_weights_from_data() -> void:
	var catalog := _catalog()
	# 3000/10 + 250 + 1.5 × 120 + 2 × 105 = 940
	assert_almost_eq(catalog.get_def("ember_fox").budget_without_kit(catalog.budget_weights), 940.0, 0.001)
	# 4400/10 + 140 + 1.5 × 200 + 2 × 60 = 1000
	assert_almost_eq(catalog.get_def("granite_ram").budget_without_kit(catalog.budget_weights), 1000.0, 0.001)


# --- combat state ----------------------------------------------------------------

func test_combat_state_is_a_separate_instance() -> void:
	var catalog := _catalog()
	var fox := catalog.get_def("ember_fox")
	var a := CombatUnit.new(fox, catalog.energy_max)
	var b := CombatUnit.new(fox, catalog.energy_max)
	a.take_damage(1000)
	a.add_energy(40)
	assert_eq(a.hp, 2000)
	assert_eq(b.hp, 3000, "another unit of the same monster is untouched")
	assert_eq(b.energy, 0)
	assert_eq(fox.hp, 3000, "the definition is untouched")
	assert_eq(a.max_hp, 3000)


func test_energy_stays_between_0_and_the_max_from_data() -> void:
	var catalog := _catalog()
	assert_eq(catalog.energy_max, 100)
	var unit := CombatUnit.new(catalog.get_def("ember_fox"), catalog.energy_max)
	assert_eq(unit.add_energy(130), 100)
	assert_true(unit.is_energy_full())
	assert_eq(unit.add_energy(-250), 0)
	assert_false(unit.is_energy_full())


func test_hp_stays_between_0_and_max() -> void:
	var catalog := _catalog()
	var unit := CombatUnit.new(catalog.get_def("granite_ram"), catalog.energy_max)
	assert_eq(unit.take_damage(5000), 0)
	assert_false(unit.is_alive())
	unit.hp = 100
	assert_eq(unit.heal(10_000), 4400)
	assert_true(unit.is_alive())


# --- errors ----------------------------------------------------------------------

func test_unknown_id_is_an_error_not_a_crash() -> void:
	var catalog := _catalog()
	assert_null(catalog.get_def("nope"))
	assert_eq(loader.errors.size(), 1)
	assert_string_contains(loader.errors[0], "nope")


func test_missing_column_is_an_error_not_a_crash() -> void:
	var catalog := _catalog("monsters_missing_column.csv")
	assert_eq(catalog.ids(), PackedStringArray())
	assert_true(Array(loader.errors).any(func(e: String) -> bool: return e.contains("role")),
			"errors: %s" % [loader.errors])


func test_invalid_rows_are_skipped_and_reported() -> void:
	var catalog := _catalog("monsters_invalid.csv")
	# Only ember_fox is valid: unknown element, unknown role, unknown passive,
	# passive and ultimate swapped (2 errors), and 0 HP are rejected.
	assert_eq(catalog.ids(), PackedStringArray(["ember_fox"]))
	assert_eq(loader.errors.size(), 6, "errors: %s" % [loader.errors])


func test_missing_balance_value_is_an_error() -> void:
	var catalog := _catalog("monsters.csv", "balance_incomplete.csv")
	assert_eq(loader.errors.size(), 4, "errors: %s" % [loader.errors])
	assert_not_null(catalog.get_def("ember_fox"))


# --- real data -------------------------------------------------------------------

func test_the_data_folder_builds_a_catalog_without_errors() -> void:
	var catalog := MonsterCatalog.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())
	assert_gt(catalog.ids().size(), 0)
	assert_gt(catalog.energy_max, 0)
