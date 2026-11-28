extends GutTest
## E8-2: sprite strips → SpriteFrames, fallback to the E2-3 placeholder.

const FIXTURES := "res://tests/fixtures/sprites"
const PLACEHOLDER_SCENE := "res://ui/components/monster_placeholder.tscn"


func before_each() -> void:
	MonsterSprites.clear_cache()


func test_strips_become_animations_with_48px_frames() -> void:
	var frames := MonsterSprites.frames_for("test_fox", FIXTURES)
	assert_not_null(frames)
	assert_eq(frames.get_frame_count("idle"), 2)
	assert_eq(frames.get_frame_count("attack"), 3)
	assert_eq(frames.get_frame_count("ko"), 1)
	var frame: AtlasTexture = frames.get_frame_texture("attack", 2)
	assert_eq(frame.region, Rect2(96, 0, 48, 48))
	assert_eq(frame.get_size(), Vector2(48, 48))


func test_only_idle_loops() -> void:
	var frames := MonsterSprites.frames_for("test_fox", FIXTURES)
	assert_true(frames.get_animation_loop("idle"))
	assert_false(frames.get_animation_loop("attack"))
	assert_false(frames.get_animation_loop("ko"), "ko holds its last frame")
	assert_eq(frames.get_animation_speed("idle"), MonsterSprites.FPS)


func test_missing_animation_is_absent_and_no_default_animation() -> void:
	var frames := MonsterSprites.frames_for("test_fox", FIXTURES)
	assert_false(frames.has_animation("cast"))
	assert_false(frames.has_animation("default"))


func test_strip_with_a_bad_width_is_skipped() -> void:
	var frames := MonsterSprites.frames_for("test_fox", FIXTURES)
	assert_false(frames.has_animation("hit"), "50 px wide strip must be skipped")


func test_no_idle_strip_means_no_frames() -> void:
	assert_null(MonsterSprites.frames_for("test_bare", FIXTURES))
	assert_null(MonsterSprites.frames_for("does_not_exist", FIXTURES))


func test_frames_are_cached() -> void:
	assert_same(MonsterSprites.frames_for("test_fox", FIXTURES), MonsterSprites.frames_for("test_fox", FIXTURES))


func test_textures_use_the_nearest_filter() -> void:
	var placeholder := _placeholder("test_fox")
	assert_eq(placeholder.get_node("Body/Sprite").texture_filter, CanvasItem.TEXTURE_FILTER_PARENT_NODE)
	assert_eq(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter"), 0)


func test_placeholder_shows_the_sprite_when_it_exists() -> void:
	var placeholder := _placeholder("test_fox")
	assert_true(placeholder.has_sprite())
	assert_false(placeholder.get_node("Body/Badge").visible)
	assert_eq(placeholder.get_animation(), "idle")


func test_placeholder_falls_back_to_the_badge_without_error() -> void:
	var placeholder := _placeholder("does_not_exist")
	assert_false(placeholder.has_sprite())
	assert_true(placeholder.get_node("Body/Badge").visible)
	placeholder.play("attack")
	assert_eq(placeholder.get_animation(), "")


func test_play_falls_back_to_idle_for_a_missing_animation() -> void:
	var placeholder := _placeholder("test_fox")
	placeholder.play("attack")
	assert_eq(placeholder.get_animation(), "attack")
	placeholder.play("cast")
	assert_eq(placeholder.get_animation(), "idle")


func _placeholder(monster_id: String) -> MonsterPlaceholder:
	var placeholder: MonsterPlaceholder = load(PLACEHOLDER_SCENE).instantiate()
	placeholder.sprites_dir = FIXTURES
	placeholder.element_id = "flame"
	placeholder.monster_id = monster_id
	add_child_autofree(placeholder)
	return placeholder
