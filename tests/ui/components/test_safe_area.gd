extends GutTest
## E10-23: the margins kept free around the game, and the caption of the navigation bar.

const VIEW := Vector2(360, 800)


func test_a_notch_and_a_gesture_bar_become_margins() -> void:
	# A 1080x2400 screen with 90 px at the top and 60 at the bottom, shown at 360x800.
	var margins := SafeArea.margins(Rect2(0, 90, 1080, 2250), Vector2(1080, 2400), VIEW, true)
	assert_eq(margins, Vector4(0, 30, 0, 20))


func test_a_phone_keeps_room_at_the_bottom_for_its_corners() -> void:
	var screen := Rect2(0, 0, 1080, 2400)
	assert_eq(SafeArea.margins(screen, screen.size, VIEW, true),
			Vector4(0, 0, 0, SafeArea.MOBILE_BOTTOM))
	assert_eq(SafeArea.margins(screen, screen.size, VIEW, false), Vector4.ZERO)
	var old := Rect2(0, 0, 720, 1280)
	assert_eq(SafeArea.margins(old, old.size, Vector2(360, 640), true), Vector4.ZERO, "16:9")


func test_a_wide_screen_centres_the_game() -> void:
	var screen := Rect2(0, 0, 768, 1024)
	assert_eq(SafeArea.margins(screen, screen.size, Vector2(480, 640), false),
			Vector4(30, 0, 30, 0))


func test_an_unknown_screen_changes_nothing() -> void:
	assert_eq(SafeArea.margins(Rect2(), Vector2.ZERO, VIEW, false), Vector4.ZERO)


func test_the_parent_follows_the_screen_and_its_resizes() -> void:
	var frame := Control.new()
	frame.size = VIEW
	add_child_autofree(frame)
	var content := Control.new()
	frame.add_child(content)
	var safe := SafeArea.new()
	safe.mobile = false
	safe.source = func() -> Dictionary:
		return {"safe": Rect2(0, 30, 360, 750), "window": VIEW}
	content.add_child(safe)
	assert_eq(content.get_rect(), Rect2(0, 30, 360, 750))
	frame.size = Vector2(480, 640)
	assert_eq(content.position.x, 30.0)
	assert_eq(content.size.x, SafeArea.MAX_WIDTH)


func test_the_nav_caption_reads_well_on_the_background() -> void:
	var nav := NavBar.new()
	add_child_autofree(nav)
	nav.set_current("storyteller")
	var caption: Label = nav.find_children("*", "Label", false, false)[0]
	var color := caption.get_theme_color("font_color")
	var contrast := (_luminance(color) + 0.05) / (_luminance(UiPalette.BACKGROUND) + 0.05)
	assert_gte(contrast, 4.5)


func _luminance(color: Color) -> float:
	var linear := color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b
