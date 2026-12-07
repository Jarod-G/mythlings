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


func test_volumes_default_to_full_and_persist() -> void:
	var settings := AudioSettings.new(PATH)
	settings.load_settings()
	assert_eq(settings.sound_volume, 100)
	assert_eq(settings.music_volume, 100)
	settings.sound_volume = 35
	settings.music_volume = 0
	settings.save_settings()
	var read := AudioSettings.new(PATH)
	read.load_settings()
	assert_eq(read.sound_volume, 35)
	assert_eq(read.music_volume, 0)
	assert_true(read.sound, "the switches are untouched")


func test_a_volume_outside_the_range_is_clamped_when_read() -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "sound_volume", 400)
	config.set_value("audio", "music_volume", -5)
	config.save(PATH)
	var read := AudioSettings.new(PATH)
	read.load_settings()
	assert_eq(read.sound_volume, 100)
	assert_eq(read.music_volume, 0)
