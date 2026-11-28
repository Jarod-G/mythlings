extends GutTest

const FIXTURES := "res://tests/fixtures/"

var loader: DataLoader


func before_each() -> void:
	loader = DataLoader.new()


func test_load_all_reads_every_table_without_errors() -> void:
	var tables := loader.load_all()
	assert_eq(loader.errors, PackedStringArray(), "Erreurs : %s" % [loader.errors])
	for table_name in DataLoader.SCHEMAS:
		assert_has(tables, table_name)
		assert_gt(tables[table_name].size(), 0, "%s est vide" % table_name)


func test_monster_rows_are_typed() -> void:
	var monsters := loader.load_table("monsters")
	var pup: Dictionary = monsters["emberpup"]
	assert_eq(pup["name"], "Emberpup")
	assert_typeof(pup["base_hp"], TYPE_INT)
	assert_eq(pup["base_hp"], 120)


func test_float_and_bool_columns_are_typed() -> void:
	var skills := loader.load_table("skills")
	assert_typeof(skills["ember_bite"]["power"], TYPE_FLOAT)
	assert_almost_eq(skills["ember_bite"]["power"], 1.2, 0.0001)
	var enemies := loader.load_table("enemies")
	assert_typeof(enemies["cinder_golem"]["is_boss"], TYPE_BOOL)
	assert_true(enemies["cinder_golem"]["is_boss"])
	assert_false(enemies["gloom_slime"]["is_boss"])


func test_unknown_table_reports_error() -> void:
	assert_eq(loader.load_table("nope").size(), 0)
	assert_eq(loader.errors.size(), 1)


func test_missing_file_reports_error() -> void:
	var rows := loader.parse_file(FIXTURES + "absent.csv", DataLoader.SCHEMAS["monsters"])
	assert_eq(rows.size(), 0)
	assert_eq(loader.errors.size(), 1)


func test_invalid_rows_are_skipped_and_reported() -> void:
	var rows := loader.parse_file(FIXTURES + "bad_monsters.csv", DataLoader.SCHEMAS["monsters"])
	# Seule la première ligne est valide : badhp (int invalide), le doublon d'okmon
	# et la ligne trop courte sont rejetés.
	assert_eq(rows.keys(), ["okmon"])
	assert_eq(rows["okmon"]["name"], "Okmon")
	assert_eq(loader.errors.size(), 3, "Erreurs : %s" % [loader.errors])


func test_header_not_matching_schema_is_rejected() -> void:
	var rows := loader.parse_file(FIXTURES + "bad_header.csv", DataLoader.SCHEMAS["monsters"])
	assert_eq(rows.size(), 0)
	assert_gt(loader.errors.size(), 0)
