extends GutTest
## #839: the Arena grade on the profile and on the public popup.


func _popup() -> PlayerPopup:
	var popup := PlayerPopup.new()
	add_child_autofree(popup)
	return popup


func test_the_popup_shows_a_known_grade_only() -> void:
	var popup := _popup()
	popup.show_loading("Lune", false)
	assert_eq(popup.get_grade_text(), "")
	popup.show_grade({"grade": "gold", "rating": 1320})
	assert_eq(popup.get_grade_text(), "Grade Or · Cote 1320")
	popup.show_loading("Brindille", false)
	assert_eq(popup.get_grade_text(), "", "the next player starts without one")
	popup.show_grade({})
	assert_eq(popup.get_grade_text(), "")


func test_the_profile_shows_this_season_and_the_last_one() -> void:
	var screen: ProfileScreen = load("res://scenes/profile/profile_screen.tscn").instantiate()
	add_child_autofree(screen)
	screen.show_arena({}, {})
	assert_eq(screen.get_arena_texts(), PackedStringArray())
	screen.show_arena({}, {"2026-10": "silver", "2026-11": "gold"})
	assert_eq(screen.get_arena_texts(), PackedStringArray(["Saison passée (novembre) : Or"]))
	screen.show_arena({"grade": "bronze", "rating": 1000}, {"2026-11": "gold"})
	assert_eq(screen.get_arena_texts(), PackedStringArray(["Grade Bronze · Cote 1000",
			"Saison passée (novembre) : Or"]))
