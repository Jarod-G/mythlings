extends GutTest
## E8-5: sound, music and vibration toggles are stored on the device, apart from PlayerState.

const PATH := "user://test_audio_settings.cfg"


func before_each() -> void:
	DirAccess.remove_absolute(PATH)


func after_all() -> void:
	DirAccess.remove_absolute(PATH)


func test_everything_is_on_without_a_file() -> void:
	var settings := AudioSettings.new(PATH)
	settings.load_settings()
	assert_true(settings.sound)
	assert_true(settings.music)
	assert_true(settings.vibration)


func test_toggles_are_saved_and_read_back_separately() -> void:
	var settings := AudioSettings.new(PATH)
	settings.sound = false
	settings.vibration = false
	assert_eq(settings.save_settings(), OK)
	var read := AudioSettings.new(PATH)
	read.load_settings()
	assert_false(read.sound)
	assert_true(read.music)
	assert_false(read.vibration)


func test_other_sections_of_the_file_are_kept() -> void:
	var config := ConfigFile.new()
	config.set_value("display", "lang", "fr")
	config.save(PATH)
	AudioSettings.new(PATH).save_settings()
	config = ConfigFile.new()
	config.load(PATH)
	assert_eq(config.get_value("display", "lang"), "fr")
	assert_true(config.get_value("audio", "music"))
