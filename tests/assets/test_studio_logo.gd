extends GutTest
## The "Mistling Studio" files (E10-47).

const DIR := "res://assets/branding/"


func test_the_icon_is_a_transparent_512_square() -> void:
	var icon := _image(DIR + "icon.png")
	assert_eq(icon.get_size(), Vector2i(512, 512))
	assert_eq(icon.get_pixel(0, 0).a, 0.0)


func test_the_logos_are_transparent_and_differ_by_their_letters() -> void:
	var dark := _image(DIR + "logo_on_dark.png")
	var light := _image(DIR + "logo_on_light.png")
	assert_eq(dark.get_size(), light.get_size())
	assert_gt(dark.get_width(), dark.get_height())
	assert_eq(dark.get_pixel(0, 0).a, 0.0)
	assert_eq(light.get_pixel(0, 0).a, 0.0)
	assert_ne(dark.get_data(), light.get_data())


## The file itself, not the imported texture.
func _image(path: String) -> Image:
	var image := Image.new()
	assert_eq(image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)), OK, path)
	return image
