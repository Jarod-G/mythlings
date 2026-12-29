extends GutTest
## #889: the awakened form is painted on the frames; the sprite files stay as they are.

const ID := "ember_fox"

var _motion_path := ""


func before_each() -> void:
	_motion_path = Motion.path
	Motion.path = "user://test_form_motion.cfg"
	Motion.set_reduced(false)
	# Other tests leave pictures and callables behind.
	MonsterSprites.rare_shown = Callable()
	MonsterSprites.awakened_form = Callable()
	MonsterSprites.clear_cache()


func after_each() -> void:
	Motion.set_reduced(false)
	Motion.path = _motion_path


func _image(form: AwakenedForm.Stage, rare := false) -> Image:
	return MonsterSprites.portrait_texture(ID, MonsterSprites.SPRITES_DIR, false, rare, form) \
			.get_image()


## Pixels drawn in `other` that `plain` does not have.
func _added(plain: Image, other: Image) -> int:
	var count := 0
	for y in plain.get_height():
		for x in plain.get_width():
			if plain.get_pixel(x, y).a == 0.0 and other.get_pixel(x, y).a > 0.0:
				count += 1
	return count


func test_the_stage_follows_the_stars_and_the_switch() -> void:
	assert_eq(AwakenedForm.stage_of(2, 5, true), AwakenedForm.Stage.NONE)
	assert_eq(AwakenedForm.stage_of(3, 5, true), AwakenedForm.Stage.RING)
	assert_eq(AwakenedForm.stage_of(5, 5, true), AwakenedForm.Stage.FULL)
	assert_eq(AwakenedForm.stage_of(5, 5, false), AwakenedForm.Stage.RING)


func test_a_silhouette_leaves_the_cached_picture() -> void:
	var cached := MonsterSprites.portrait_texture(ID)
	var before := cached.get_image().get_data()
	MonsterPortrait.silhouette_of(cached)
	assert_eq(cached.get_image().get_data(), before)


func test_the_body_stays_in_front() -> void:
	var plain := _image(AwakenedForm.Stage.NONE)
	var ring := _image(AwakenedForm.Stage.RING)
	var full := _image(AwakenedForm.Stage.FULL)
	assert_gt(_added(plain, ring), 0)
	assert_gt(_added(plain, full), _added(plain, ring) * 4)
	for y in plain.get_height():
		for x in plain.get_width():
			var pixel := plain.get_pixel(x, y)
			# Only the lightest parts take the light of the element.
			if pixel.a == 1.0 and pixel.v < AwakenedForm.LIGHT_VALUE:
				assert_eq(full.get_pixel(x, y), pixel)


func test_the_rare_colours_stay() -> void:
	assert_ne(_image(AwakenedForm.Stage.FULL, true).get_data(),
			_image(AwakenedForm.Stage.FULL).get_data())


func test_flames_move_unless_motion_is_reduced() -> void:
	var frames := MonsterSprites.frames_for(ID, MonsterSprites.SPRITES_DIR, false,
			AwakenedForm.Stage.FULL)
	assert_eq(frames.get_frame_count(&"idle"), AwakenedForm.PHASES)
	assert_ne(frames.get_frame_texture(&"idle", 1).get_image().get_data(),
			frames.get_frame_texture(&"idle", 0).get_image().get_data())
	Motion.set_reduced(true)
	var still := MonsterSprites.frames_for(ID, MonsterSprites.SPRITES_DIR, false,
			AwakenedForm.Stage.FULL)
	assert_eq(still.get_frame_count(&"idle"), 1)
