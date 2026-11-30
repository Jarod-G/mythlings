extends GutTest
## The app icon files (E10-41): wired in the project and the Android preset, at Android's sizes.

const DIR := "res://assets/icon/"
const PRESET_ICONS := {
	"main_192x192": ["legacy", 192],
	"adaptive_foreground_432x432": ["adaptive_foreground", 432],
	"adaptive_background_432x432": ["adaptive_background", 432],
	"adaptive_monochrome_432x432": ["adaptive_monochrome", 432],
}


func test_the_android_preset_uses_icons_of_the_right_size() -> void:
	var presets := ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	for key: String in PRESET_ICONS:
		var path: String = DIR + PRESET_ICONS[key][0] + ".png"
		assert_eq(presets.get_value("preset.0.options", "launcher_icons/" + key), path)
		assert_eq(_image(path).get_size(), Vector2i.ONE * PRESET_ICONS[key][1], key)


func test_the_project_icon_is_the_store_icon() -> void:
	assert_eq(ProjectSettings.get_setting("application/config/icon"), DIR + "store.png")
	assert_eq(_image(DIR + "store.png").get_size(), Vector2i(512, 512))


func test_the_layers_stay_in_the_safe_circle() -> void:
	for layer: String in ["adaptive_foreground", "adaptive_monochrome"]:
		var image := _image(DIR + layer + ".png")
		var centre := Vector2(image.get_size()) / 2.0
		var farthest := 0.0
		for y in image.get_height():
			for x in image.get_width():
				# Resampling leaves a faint fringe around the drawing.
				if image.get_pixel(x, y).a > 0.5:
					farthest = maxf(farthest, Vector2(x + 0.5, y + 0.5).distance_to(centre))
		assert_between(farthest, 100.0, 132.0, layer)


func test_the_background_covers_its_layer() -> void:
	assert_eq(_image(DIR + "adaptive_background.png").detect_alpha(), Image.ALPHA_NONE)


## The file itself, not the imported texture.
func _image(path: String) -> Image:
	var image := Image.new()
	assert_eq(image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)), OK, path)
	return image
