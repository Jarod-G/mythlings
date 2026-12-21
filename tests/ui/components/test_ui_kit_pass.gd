extends GutTest
## UI kit pass (#698): a name under every nav tab, a dot badge, named currency chips.


func test_every_tab_has_its_name_under_it() -> void:
	var nav := NavBar.new()
	add_child_autofree(nav)
	nav.size = Vector2(360, 80)
	assert_eq(nav.get_tab_caption("home"), "Aventure")
	for tab in NavBar.TABS:
		assert_ne(nav.get_tab_caption(tab), "", tab)
	nav.set_current("shop")
	assert_eq(nav.get_caption(), "Marché")


func test_nav_badge_is_a_small_dot() -> void:
	var nav := NavBar.new()
	add_child_autofree(nav)
	nav.set_badge("events", true)
	assert_true(nav.has_badge("events"))
	var badge: Badge = nav.get_tab_button("events").get_child(0)
	assert_eq(badge.get_text(), "")
	assert_lte(badge.custom_minimum_size.x, 12.0)


func test_named_chip_shows_the_currency_name() -> void:
	var chip := CurrencyChip.new()
	add_child_autofree(chip)
	chip.show_amount("gold", 120)
	assert_eq(chip.get_name_text(), "")
	chip.set_named(true)
	assert_eq(chip.get_name_text(), "Or")
	chip.show_amount("scales", 3)
	assert_eq(chip.get_name_text(), "Écailles")
