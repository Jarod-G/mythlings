extends GutTest
## #780: the camp of a rank and the next one.


func test_the_stages_of_the_data() -> void:
	var loader := DataLoader.new()
	var camps := CampStages.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(camps.ids().size(), 21, "a 7 x 3 sheet")
	assert_eq(camps.stage_of(1), "house_01")
	assert_eq(camps.stage_of(4), "house_01")
	assert_eq(camps.stage_of(5), "house_02")
	assert_eq(camps.stage_of(10), "house_03")
	assert_eq(camps.stage_of(100), "house_21")
	assert_eq(camps.index_of(45), 9)
	assert_eq(camps.next_after(1), {"id": "house_02", "rank": 5})
	assert_eq(camps.next_after(100), {})
