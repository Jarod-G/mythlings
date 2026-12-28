extends GutTest
## #869: which pictures of the camp an hour shows.


func test_the_hours_of_the_day() -> void:
	var hours := CampHours.load_from(DataLoader.new())
	var expected := {0: "night", 5: "night", 6: "morning", 9: "morning", 10: "day", 17: "day",
			18: "evening", 20: "evening", 21: "night", 23: "night"}
	for hour: int in expected:
		assert_eq(hours.at(hour), expected[hour], "%d h" % hour)


func test_every_hour_has_its_two_pictures() -> void:
	for hour in ["morning", "day", "evening", "night"]:
		assert_eq(CampArt.ground_of(hour).get_size(), CampArt.GROUND_SIZE, hour)
		assert_eq(CampArt.house_of(hour).get_size(), CampArt.FRAME * Vector2(7, 3), hour)
