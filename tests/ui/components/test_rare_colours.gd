extends GutTest
## E4 #736: the rare colours, recoloured from the usual sprite.


func after_each() -> void:
	MonsterSprites.rare_shown = Callable()
	MonsterSprites.clear_cache()


func _is_fox(id: String) -> bool:
	return id == "ember_fox"


func _picture(id: String, rare: bool) -> Image:
	return MonsterSprites.portrait_texture(id, MonsterSprites.SPRITES_DIR, false, rare).get_image()


func test_every_monster_has_colours_of_its_own() -> void:
	var rows := DataLoader.new().load_table("rare_colours")
	for id: String in DataLoader.new().load_table("monsters"):
		assert_true(rows.has(id), id)
		assert_ne(_picture(id, true).get_data(), _picture(id, false).get_data(), id)


func test_outlines_greys_and_whites_stay() -> void:
	var usual := _picture("ember_fox", false)
	var rare := _picture("ember_fox", true)
	for y in usual.get_height():
		for x in usual.get_width():
			var pixel := usual.get_pixel(x, y)
			if pixel.v <= MonsterSprites.DYED_VALUE or pixel.s <= MonsterSprites.DYED_SATURATION:
				assert_eq(rare.get_pixel(x, y), pixel, "%d,%d" % [x, y])


func test_a_tint_dyes_the_whites_but_not_the_outlines() -> void:
	var usual := _picture("yuki_onna", false)
	var rare := _picture("yuki_onna", true)
	var tinted := 0
	for y in usual.get_height():
		for x in usual.get_width():
			var pixel := usual.get_pixel(x, y)
			if pixel.a > 0.0 and pixel.v <= MonsterSprites.DYED_VALUE:
				assert_eq(rare.get_pixel(x, y), pixel, "%d,%d" % [x, y])
			elif pixel.a > 0.0 and pixel.s <= MonsterSprites.DYED_SATURATION:
				tinted += int(rare.get_pixel(x, y) != pixel)
	assert_gt(tinted, 0)


func test_only_the_players_monsters_wear_them() -> void:
	MonsterSprites.rare_shown = _is_fox
	var card := MonsterCard.new()
	add_child_autofree(card)
	card.show_monster("ember_fox", "flame", "common", {"level": 1, "stars": 0})
	assert_true(card.has_rare_star())
	var mine := MonsterPortrait.new()
	var enemy := MonsterPortrait.new()
	enemy.usual_colours = true
	for portrait: MonsterPortrait in [mine, enemy]:
		add_child_autofree(portrait)
		portrait.show_monster("ember_fox", "flame", true)
	assert_eq(mine.get_child(1).texture.get_image().get_data(), _picture("ember_fox", true).get_data())
	assert_eq(enemy.get_child(1).texture.get_image().get_data(), _picture("ember_fox", false).get_data())


func test_a_duplicate_that_unlocks_them_is_revealed() -> void:
	var entry := {"kind": "capture", "monster_id": "ember_fox", "new": false, "rare_unlocked": true}
	assert_eq(CaptureReveal.count_new([entry]), 1)
	var reveal := CaptureReveal.new()
	add_child_autofree(reveal)
	assert_true(reveal.play([entry]))
	assert_eq(reveal.get_title_text(), tr("ui.reveal.rare"))
