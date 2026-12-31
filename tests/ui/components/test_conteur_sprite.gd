extends GutTest
## E16-12: the layered Storyteller sprite.

const SETTINGS := "user://test_conteur_motion.cfg"


func before_each() -> void:
	DirAccess.remove_absolute(SETTINGS)
	Motion.path = SETTINGS
	Motion.load_setting()


func after_all() -> void:
	DirAccess.remove_absolute(SETTINGS)
	Motion.path = Motion.DEFAULT_PATH
	Motion.load_setting()


func _sprite(placeholders: bool) -> ConteurSprite:
	var sprite := ConteurSprite.new()
	sprite.placeholders = placeholders
	add_child_autofree(sprite)
	return sprite


func test_the_default_look_is_always_drawn() -> void:
	var sprite := _sprite(false)
	assert_true(sprite.get_layer("base").visible)
	sprite.set_look("gilded")
	assert_true(sprite.get_layer("base").visible, "a look without art falls back")


func test_gear_without_art_is_not_drawn() -> void:
	var sprite := _sprite(false)
	sprite.set_equipped({"hat": "scholar_hat:rare:3"})
	assert_false(sprite.get_layer("hat").visible)


func test_one_layer_per_worn_slot_above_the_right_ones() -> void:
	var sprite := _sprite(true)
	sprite.set_equipped({"hat": "scholar_hat:rare:3", "cape": "wind_cape:common:0", "robe": null})
	assert_true(sprite.get_layer("hat").visible)
	assert_true(sprite.get_layer("cape").visible)
	assert_false(sprite.get_layer("robe").visible)
	assert_lt(sprite.get_layer("cape").get_index(), sprite.get_layer("base").get_index())
	assert_gt(sprite.get_layer("hat").get_index(), sprite.get_layer("base").get_index())
	sprite.set_equipped({})
	assert_false(sprite.get_layer("hat").visible)


func test_the_palette_follows_the_rarity_and_the_glow_the_forge() -> void:
	var sprite := _sprite(true)
	for rarity: String in ConteurSprite.PALETTES:
		sprite.set_equipped({"hat": "scholar_hat:%s:0" % rarity})
		var material: ShaderMaterial = sprite.get_layer("hat").material
		assert_eq(material.get_shader_parameter("mid"), ConteurSprite.PALETTES[rarity][1])
		assert_eq(material.get_shader_parameter("glow").a, 0.0)
		assert_eq(sprite.get_sparkling().size(), 1 if rarity == "mythic" else 0)
	sprite.set_equipped({"hat": "scholar_hat:rare:10"})
	assert_eq(sprite.get_layer("hat").material.get_shader_parameter("glow"),
			ConteurSprite.GLOW_PLUS_10)


func test_a_one_frame_base_breathes_as_one_block() -> void:
	var sprite := _sprite(false)
	sprite.size = Vector2(96, 96)
	sprite.set_pose("listen")
	sprite.set_process(false)
	sprite._process(ConteurSprite.BREATH_SECONDS / 2.0)
	assert_almost_eq(sprite.get_body().scale.y, 1.0 + ConteurSprite.BREATH_STRETCH, 0.001)
	assert_eq(sprite.get_body().position.y, -2.0, "one art pixel at x2")
	assert_eq(sprite.get_layer("hat").get_parent(), sprite.get_body())


func test_reduce_motion_stops_the_breath() -> void:
	var config := ConfigFile.new()
	config.set_value(Motion.SECTION, Motion.KEY, true)
	config.save(SETTINGS)
	Motion.load_setting()
	var sprite := _sprite(false)
	sprite.set_pose("listen")
	sprite.set_process(false)
	sprite._process(ConteurSprite.BREATH_SECONDS / 2.0)
	assert_eq(sprite.get_body().scale, Vector2.ONE)
	assert_eq(sprite.get_body().position, Vector2.ZERO)


## #1017
func _file(sprite: ConteurSprite) -> String:
	var texture: AtlasTexture = sprite.get_layer("base").texture
	return texture.atlas.resource_path.get_file().get_basename()


func test_it_wears_the_outfit_and_keeps_its_idle_picture_without_an_animation() -> void:
	ConteurArt.worn_source = func() -> String: return "druid"
	var sprite: ConteurSprite = add_child_autofree(ConteurSprite.new())
	assert_eq(_file(sprite), "druid_idle")
	sprite.play(ConteurArt.WALK)
	assert_eq(_file(sprite), "druid_idle")
	sprite.play(ConteurArt.JOY)
	assert_eq(_file(sprite), "druid_joy")
	ConteurArt.worn_source = func() -> String: return "night"
	sprite.hide()
	sprite.show()
	assert_eq(_file(sprite), "night_joy", "new clothes show at the next visit")
	sprite.set_outfit("skald")
	assert_eq(_file(sprite), "skald_joy")
	ConteurArt.worn_source = Callable()


func test_its_feet_stand_on_the_48_canvas_ones_and_it_holds_the_first_picture_when_still() -> void:
	var sprite: ConteurSprite = add_child_autofree(ConteurSprite.new())
	sprite.size = Vector2(96, 96)
	var base := sprite.get_layer("base")
	assert_eq(base.position.y + ConteurArt.FEET_ROW * 2.0, ConteurSprite.FEET_ROW * 2.0)
	assert_eq(base.position.x + base.size.x / 2.0, 48.0)
	sprite.still = true
	sprite.play(ConteurArt.WALK)
	sprite._process(0.35)
	assert_eq((base.texture as AtlasTexture).region.position.x, 0.0)
