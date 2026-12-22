extends GutTest
## #780: the camp of a rank and the next one.


func test_the_stages_of_the_data() -> void:
	var loader := DataLoader.new()
	var camps := CampStages.load_from(loader)
	assert_eq(loader.errors, PackedStringArray())
	assert_eq(camps.ids(), ["camp", "camp_cabin", "camp_tower"] as Array[String])
	assert_eq(camps.stage_of(1), "camp")
	assert_eq(camps.stage_of(14), "camp")
	assert_eq(camps.stage_of(15), "camp_cabin")
	assert_eq(camps.stage_of(99), "camp_tower")
	assert_eq(camps.next_after(1), {"id": "camp_cabin", "rank": 15})
	assert_eq(camps.next_after(35), {})
	for id in camps.ids():
		assert_true(ResourceLoader.exists(ProfileScreen.BANNER % id), id)
