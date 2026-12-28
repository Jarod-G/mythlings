extends GutTest
## E8-4: sprites are brought to Endesga 32, without the colors reserved to other elements.

const MIST := "b55088"
const LIGHT := "ffffff"


func _image(colors: Array) -> Image:
	var image := Image.create_empty(colors.size(), 1, false, Image.FORMAT_RGBA8)
	for i in colors.size():
		image.set_pixel(i, 0, colors[i])
	return image


func _hex(image: Image, x: int) -> String:
	return image.get_pixel(x, 0).to_html(false)


func test_opaque_pixels_take_the_nearest_palette_color() -> void:
	var out := PaletteQuantizer.quantize(_image([Color("e53c45"), Color("181426"), Color("0099db")]),
			PaletteQuantizer.palette_for("flame"))
	assert_eq([_hex(out, 0), _hex(out, 1), _hex(out, 2)], ["e43b44", "181425", "0099db"])


func test_transparent_pixels_are_left_alone() -> void:
	var out := PaletteQuantizer.quantize(_image([Color(0.2, 0.4, 0.6, 0.0)]),
			PaletteQuantizer.palette_for("flame"))
	assert_eq(out.get_pixel(0, 0), _image([Color(0.2, 0.4, 0.6, 0.0)]).get_pixel(0, 0))


func test_the_source_image_is_not_changed() -> void:
	var source := _image([Color("e53c45")])
	PaletteQuantizer.quantize(source, PaletteQuantizer.palette_for("flame"))
	assert_eq(_hex(source, 0), "e53c45")


func test_mist_and_light_colors_are_reserved() -> void:
	var out := PaletteQuantizer.quantize(_image([Color("ffffff"), Color("b55088")]),
			PaletteQuantizer.palette_for("frost"))
	assert_eq(_hex(out, 0), "c0cbdc")
	assert_eq(_hex(out, 1), "68386c")


func test_light_greys_stay_apart_without_white() -> void:
	var out := PaletteQuantizer.quantize(_image([Color("ffffff"), Color("b0b8c8")]),
			PaletteQuantizer.palette_for("frost"))
	assert_ne(_hex(out, 0), _hex(out, 1))


func test_a_monster_may_use_its_own_element_color() -> void:
	assert_has(PaletteQuantizer.palette_for("mist"), MIST)
	assert_does_not_have(PaletteQuantizer.palette_for("mist"), LIGHT)
	assert_has(PaletteQuantizer.palette_for("light"), LIGHT)


## Every monster strip in the game, against the data that gives its element.
func test_committed_sprites_follow_the_palette() -> void:
	var loader := DataLoader.new()
	var rows := loader.load_table("monsters")
	rows.merge(loader.load_table("enemies"))
	var checked := 0
	for file in ResourceLoader.list_directory(MonsterSprites.SPRITES_DIR):
		if not file.begins_with("monster_") or not file.ends_with(".png"):
			continue
		var id := PaletteQuantizer.monster_id_of(file)
		assert_true(rows.has(id), "%s names no monster" % file)
		if not rows.has(id):
			continue
		var allowed := PaletteQuantizer.palette_for(rows[id]["element"], id)
		var image: Image = load(MonsterSprites.SPRITES_DIR.path_join(file)).get_image()
		var wrong := {}
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x, y)
				if pixel.a > 0.0 and not pixel.to_html(false) in allowed:
					wrong[pixel.to_html(false)] = true
		assert_eq(wrong.keys(), [], file)
		checked += 1
	assert_gt(checked, 0)


func test_monster_id_of_a_strip_name() -> void:
	assert_eq(PaletteQuantizer.monster_id_of("monster_ember_fox_idle.png"), "ember_fox")
	assert_eq(PaletteQuantizer.monster_id_of("icon_element_flame.png"), "")


## E8-6: no monster or enemy is left on its placeholder.
func test_every_monster_and_enemy_has_its_idle_strip() -> void:
	var loader := DataLoader.new()
	var ids: Array = loader.load_table("monsters").keys() + loader.load_table("enemies").keys()
	var missing := ids.filter(func(id: String) -> bool:
		return MonsterSprites.frames_for(id) == null)
	assert_eq(missing, [])


func test_only_the_two_pale_spirits_may_keep_white() -> void:
	var white := UiPalette.element("light").to_html(false)
	for id: String in PaletteQuantizer.WHITE_ALLOWED:
		assert_true(white in PaletteQuantizer.palette_for("frost", id), id)
	assert_eq(PaletteQuantizer.WHITE_ALLOWED, ["yuki_onna", "kyubi_kitsune", "amarok_wolf"] as Array[String])
	assert_false(white in PaletteQuantizer.palette_for("frost", "pond_kappa"))
	assert_false(white in PaletteQuantizer.palette_for("frost"))
	assert_true(white in PaletteQuantizer.palette_for("light"), "Light keeps its own color")
