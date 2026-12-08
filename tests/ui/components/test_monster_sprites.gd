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
	var frame := frames.get_frame_texture("attack", 2)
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


## E15-5: the six Norse monsters of region 4 have their sprite (ids decided on #504).
func test_the_region_4_monsters_have_their_sprites() -> void:
	for id in ["stone_troll", "huginn_raven", "sleipnir_steed", "surtr_ember", "ratatoskr",
			"jormungandr_coil"]:
		assert_not_null(MonsterSprites.frames_for(id), id)
		assert_true(FileAccess.file_exists("res://assets/sprites/monster_%s_idle.png" % id), id)


## E10-54: the visible pixels, not the 48x48 cell, decide where a monster stands.
func test_the_visible_pixels_are_centred_with_the_feet_on_the_bottom_row() -> void:
	var strip := Image.create_empty(96, 48, false, Image.FORMAT_RGBA8)
	strip.fill_rect(Rect2i(2, 4, 10, 20), Color.WHITE)  # frame 0: x 2-12, y 4-24
	strip.fill_rect(Rect2i(48 + 6, 10, 10, 20), Color.WHITE)  # frame 1: x 6-16, y 10-30
	# Together x 2-16 (14 wide) and y 4-30: centred means x 17-31, feet means ending at 48.
	assert_eq(MonsterSprites._offset_of(strip), Vector2i(15, 18))


func test_a_centred_sprite_is_not_moved_and_a_shipped_one_stands_on_the_bottom_row() -> void:
	var centred := Image.create_empty(48, 48, false, Image.FORMAT_RGBA8)
	centred.fill_rect(Rect2i(14, 20, 20, 28), Color.WHITE)
	assert_eq(MonsterSprites._offset_of(centred), Vector2i.ZERO)
	var frames := MonsterSprites.frames_for("ember_fox")
	var image := frames.get_frame_texture(&"idle", 0).get_image()
	assert_eq(image.get_used_rect().end.y, 48, "feet on the bottom row")
	var rect := image.get_used_rect()
	assert_lte(absi(rect.position.x - (48 - rect.end.x)), 1, "centred")


## Portraits are centred both ways, not stood on a ground.
func test_a_portrait_is_centred_both_ways() -> void:
	var strip := Image.create_empty(48, 48, false, Image.FORMAT_RGBA8)
	strip.fill_rect(Rect2i(0, 30, 10, 18), Color.WHITE)
	assert_eq(MonsterSprites._offset_of(strip, true), Vector2i(19, -15))
	var texture := MonsterSprites.portrait_texture("ember_fox")
	var rect := texture.get_image().get_used_rect()
	assert_lte(absi(rect.position.x - (48 - rect.end.x)), 1, "centred across")
	assert_lte(absi(rect.position.y - (48 - rect.end.y)), 1, "centred down")
	assert_null(MonsterSprites.portrait_texture("does_not_exist"))


## E10-54: in a fight the body is as wide as the bars, and the monster stands over their middle.
func test_in_a_fight_the_sprite_is_centred_over_the_bars() -> void:
	var view := CombatUnitView.new()
	add_child_autofree(view)
	view.show_unit("p0", {"monster_id": "ember_fox", "hp": 10, "max_hp": 10, "energy": 0,
			"max_energy": 100, "shield": 0, "statuses": [], "alive": true}, "flame")
	await wait_process_frames(3)
	var body: Control = view.placeholder.get_node("Body")
	var bar: Control = view.placeholder.get_node("HpBar")
	assert_eq(body.size.x, CombatUnitView.BAR_WIDTH)
	assert_eq(view.placeholder.get_node("Body/Sprite").position.x, bar.size.x / 2.0)
