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


func test_icons_and_layers_exist_and_fit_the_palette() -> void:
	var rules := StorytellerGear.load_from(DataLoader.new())
	for model: String in rules.models():
		_check("%s/icons/%s.png" % [DIR, model], 32)
		_check("%s/%s_%s.png" % [DIR, rules.slot_of(model), model], 48)
