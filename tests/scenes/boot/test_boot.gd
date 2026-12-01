extends GutTest
## E10-48: the studio intro, then the game.

const BOOT := "res://scenes/boot/boot.tscn"

var _loaded := 0


func _make(speed := 1.0) -> Boot:
	_loaded = 0
	var boot: Boot = load(BOOT).instantiate()
	boot.load_next = func() -> void: _loaded += 1
	boot.speed = speed
	add_child_autofree(boot)
	return boot


func test_the_game_starts_on_the_intro_with_the_splash_and_background_of_the_studio() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), BOOT)
	assert_eq(ProjectSettings.get_setting("application/boot_splash/image"),
			"res://assets/branding/splash.png")
	assert_true((ProjectSettings.get_setting("application/boot_splash/bg_color") as Color).is_equal_approx(UiPalette.BACKGROUND))
	assert_true(ProjectSettings.get_setting("application/boot_splash/show_image", true))


func test_the_intro_shows_the_studio_then_the_title_then_loads_the_game() -> void:
	var boot := _make(40.0)
	assert_eq(boot.get_title_label().modulate.a, 0.0)
	assert_eq(_loaded, 0)
	await wait_seconds(0.5)
	assert_eq(_loaded, 1)
	assert_true(boot.is_done())
	assert_eq(boot.get_title_label().text, "Mythlings")


func test_a_tap_skips_to_the_game_once() -> void:
	var boot := _make()
	var tap := InputEventMouseButton.new()
	tap.pressed = true
	tap.button_index = MOUSE_BUTTON_LEFT
	boot._input(tap)
	assert_eq(_loaded, 1)
	boot.skip()
	assert_eq(_loaded, 1, "the game loads once")


func test_the_intro_is_short() -> void:
	assert_lte(Boot.STUDIO_SECONDS + Boot.TITLE_SECONDS, 3.0)
	assert_almost_eq(Boot.STUDIO_SECONDS, 1.5, 0.01)
