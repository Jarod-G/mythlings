extends GutTest
## E3-3: every monster has its French description and Grimoire entry.

const STRINGS := "res://data/i18n/strings.csv"


func _strings() -> Dictionary:
	var file := FileAccess.open(STRINGS, FileAccess.READ)
	var rows := {}
	while not file.eof_reached():
		var fields := file.get_csv_line()
		if fields.size() == 2:
			assert_false(rows.has(fields[0]), "duplicate key " + fields[0])
			rows[fields[0]] = fields[1]
	return rows


func test_every_monster_has_a_description_and_a_grimoire_entry() -> void:
	var rows := _strings()
	var ids := MonsterCatalog.load_from(DataLoader.new()).ids()
	assert_eq(ids.size(), 30)
	var seen := {}
	for id in ids:
		for field: String in ["description", "grimoire"]:
			var text: String = rows.get("monster.%s.%s" % [id, field], "")
			assert_false(text.strip_edges().is_empty(), "%s.%s" % [id, field])
			assert_false(seen.has(text), "%s.%s repeats a text" % [id, field])
			seen[text] = true
