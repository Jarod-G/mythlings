extends GutTest
## E10-60: a comma inside a French text must be quoted, or Godot keeps only what comes before it.

const STRINGS := "res://data/i18n/strings.csv"


func test_every_row_has_exactly_two_columns() -> void:
	var file := FileAccess.open(STRINGS, FileAccess.READ)
	var header := file.get_csv_line()
	assert_eq(header, PackedStringArray(["key", "fr"]))
	var rows := 0
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() == 1 and line[0] == "":
			continue
		rows += 1
		assert_eq(line.size(), 2, "%s: quote the text that holds a comma" % line[0])
	assert_gt(rows, 100)
