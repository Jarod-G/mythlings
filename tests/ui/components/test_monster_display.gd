extends GutTest
## E10-55: small monsters are drawn a little larger, display only.


func test_every_listed_monster_exists_and_scales_stay_modest() -> void:
	var ids := MonsterCatalog.load_from(DataLoader.new()).ids()
	for id: String in MonsterDisplay.SCALES:
		assert_true(id in ids, id)
		assert_between(MonsterDisplay.scale_of(id), 1.0, 1.5, id)
	assert_eq(MonsterDisplay.scale_of("moss_toad"), 1.0, "unlisted: 1")


func test_a_scaled_monster_keeps_its_feet_in_a_fight() -> void:
	var scene: MonsterPlaceholder = load("res://ui/components/monster_placeholder.tscn").instantiate()
	scene.monster_id = "ember_fox"
	add_child_autofree(scene)
	var sprite: AnimatedSprite2D = scene.get_node("Body/Sprite")
	assert_eq(sprite.scale, Vector2.ONE * 1.25)
	assert_eq(sprite.position.y + 21.0 * sprite.scale.y, 48.0, "the ground line stays at the feet of the body")
	scene.monster_id = "moss_toad"
	assert_eq(sprite.scale, Vector2.ONE)
	assert_eq(sprite.position.y, 27.0)


func test_a_portrait_is_scaled_from_the_ground_line() -> void:
	var portrait := MonsterPortrait.new()
	portrait.size = Vector2(96, 96)
	add_child_autofree(portrait)
	portrait.show_monster("ember_fox", "flame", true)
	await wait_process_frames(2)
	var sprite: TextureRect = portrait.get_child(1)
	assert_eq(sprite.scale, Vector2.ONE * 1.25)
	assert_eq(sprite.pivot_offset, Vector2(48, 90), "row 45 of 48, twice")
