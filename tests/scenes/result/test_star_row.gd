extends GutTest
## Player report of 29/12: white squares in place of the stars.


func test_the_row_holds_its_pictures() -> void:
	var row := StarRow.new()
	add_child_autofree(row)
	for name: String in ["_off", "_on"]:
		assert_not_null(row.get(name), name)
