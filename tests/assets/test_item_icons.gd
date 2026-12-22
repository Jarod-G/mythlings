extends GutTest
## #697: the approved gear art, built by tools/art/build_item_icons.gd.

const DIR := "res://assets/sprites/storyteller"
const KEYS := ["7f007f", "bf00bf", "ff00ff"]


func _check(path: String, size: int) -> void:
	var image: Image = (load(path) as Texture2D).get_image() if ResourceLoader.exists(path) else null
	assert_not_null(image, path)
	if image == null:
		return
	assert_eq(image.get_size(), Vector2i(size, size), path)
	assert_gt(image.get_used_rect().size.x, 0, "%s is not empty" % path)
	var bad := {}
	for y in size:
		for x in size:
			var c := image.get_pixel(x, y)
			if c.a > 0.5 and not (c.to_html(false) in UiPalette.SOURCE or c.to_html(false) in KEYS):
				bad[c.to_html(false)] = true
	assert_eq(bad.keys(), [], "%s off palette" % path)


func test_icons_fit_the_palette_and_no_item_is_drawn_worn() -> void:
	var rules := StorytellerGear.load_from(DataLoader.new())
	for model: String in rules.models():
		_check("%s/icons/%s.png" % [DIR, model], 32)
		assert_false(ResourceLoader.exists("%s/%s_%s.png" % [DIR, rules.slot_of(model), model]),
				"%s has no worn layer" % model)


func test_the_slot_tile_shows_the_item_art() -> void:
	var tile := GearTile.new("hat")
	add_child_autofree(tile)
	tile.show_item("duelist_hat:rare:2")
	assert_true(tile.has_art())
	tile.show_item(null)
	assert_false(tile.has_art())
