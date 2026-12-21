extends GutTest
## E16 #696: the item icon.


func test_badge_only_when_forged() -> void:
	var plain := ItemIcon.new("hat", "no_such_model", "rare", 0)
	var forged := ItemIcon.from_key("hat", "no_such_model:epic:7")
	add_child_autofree(plain)
	add_child_autofree(forged)
	assert_eq(plain.get_badge_text(), "")
	assert_eq(forged.get_badge_text(), "+7")
	assert_eq(forged.rarity, "epic")


func test_falls_back_to_glyph_without_art() -> void:
	var icon := ItemIcon.new("robe", "no_such_model", "common", 0)
	add_child_autofree(icon)
	assert_false(icon.has_art())
	assert_eq(icon.custom_minimum_size, Vector2(ItemIcon.SIZE, ItemIcon.SIZE))
