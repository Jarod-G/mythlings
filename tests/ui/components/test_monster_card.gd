extends GutTest
## E11-4: one monster card for every grid and list.


func _card() -> MonsterCard:
	var card := MonsterCard.new()
	card.size = Vector2(78, 128)
	add_child_autofree(card)
	return card


func test_an_owned_monster_shows_its_level_stars_element_and_rarity() -> void:
	var card := _card()
	card.show_monster("ember_fox", "flame", "rare", {"level": 12, "stars": 2})
	assert_eq(card.get_level_text(), tr("ui.team.level") % 12)
	assert_false(card.get_portrait().is_silhouette())
	assert_eq(card.get_backdrop().element_id, "flame")
	assert_eq(card.get_frame_color(), MonsterCard.RARITY_COLORS["rare"])
	assert_false(card.has_max_outline())


func test_a_monster_not_owned_is_a_silhouette_without_level() -> void:
	var card := _card()
	card.show_monster("ember_fox", "flame", "epic", {})
	assert_true(card.get_portrait().is_silhouette())
	assert_eq(card.get_level_text(), "")
	card.show_monster("ember_fox", "flame", "epic", {}, false)
	assert_eq(card.get_backdrop().element_id, "", "never met: neutral")
	assert_eq(card.get_frame_color(), UiPalette.MUTED)


func test_max_awakening_alert_and_lines() -> void:
	var card := _card()
	card.show_monster("ember_fox", "flame", "common",
			{"level": 60, "stars": PlayerState.STARS_MAX})
	assert_true(card.has_max_outline())
	assert_false(card.has_alert())
	card.set_alert(true)
	assert_true(card.has_alert())
	assert_eq(card.add_line("1.2k").text, "1.2k")
