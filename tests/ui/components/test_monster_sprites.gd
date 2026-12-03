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


## E8-4: the shipped sprites show where a monster is drawn.
func test_a_shipped_sprite_keeps_its_element_icon() -> void:
	var placeholder: MonsterPlaceholder = load("res://ui/components/monster_placeholder.tscn").instantiate()
	placeholder.element_id = "flame"
	placeholder.monster_id = "ember_fox"
	add_child_autofree(placeholder)
	assert_true(placeholder.has_sprite())
	assert_eq(placeholder.get_corner_icon().texture, load(ElementBadge.ICON_PATH % "flame"))
	placeholder.monster_id = "no_such_monster"
	assert_false(placeholder.has_sprite())
	assert_null(placeholder.get_corner_icon())


func test_a_one_shot_animation_goes_back_to_idle() -> void:
	var placeholder: MonsterPlaceholder = load("res://ui/components/monster_placeholder.tscn").instantiate()
	placeholder.monster_id = "ember_fox"
	add_child_autofree(placeholder)
	placeholder.play("attack")
	assert_eq(placeholder.get_animation(), "idle", "no attack strip yet")


func test_the_replay_draws_the_sprites_of_its_units() -> void:
	var view := CombatUnitView.new()
	add_child_autofree(view)
	view.show_unit("p0", {"monster_id": "ember_fox", "hp": 10, "max_hp": 10, "energy": 0,
			"max_energy": 100, "shield": 0, "statuses": [], "alive": true}, "flame")
	assert_true(view.placeholder.has_sprite())


func test_placement_draws_sprites_and_keeps_badges_for_the_others() -> void:
	var slot := PlacementSlot.new(0, 0)
	add_child_autofree(slot)
	slot.show_monster(0, "flame", "ember_fox")
	assert_true(slot.get_portrait().visible)
	assert_false(slot.get_badge().visible)
	slot.show_monster(1, "flame", "no_such_monster")
	assert_false(slot.get_portrait().visible)
	assert_true(slot.get_badge().visible)
	slot.show_monster(-1)
	assert_false(slot.get_portrait().visible)
	assert_false(slot.get_badge().visible)


## E15-2: the six yōkai of region 3 have their sprite.
func test_the_region_3_monsters_have_their_sprites() -> void:
	for id in ["pond_kappa", "stone_komainu", "karasu_tengu", "jorogumo_weaver", "yuki_onna",
			"kyubi_kitsune"]:
		assert_not_null(MonsterSprites.frames_for(id), id)
		assert_true(FileAccess.file_exists("res://assets/sprites/monster_%s_idle.png" % id), id)
