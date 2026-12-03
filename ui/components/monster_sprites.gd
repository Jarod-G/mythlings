class_name MonsterSprites
extends RefCounted
## Turns `assets/sprites/monster_<id>_<anim>.png` strips into a `SpriteFrames`, at runtime,
## with no manual import step (contract C2: horizontal strips of 48×48 frames).
## See assets/sprites/README.md. Display only.
##
## E10-54: each frame is placed by the visible pixels of the monster's idle strip, not by its 48x48
## cell: centred horizontally, feet on the bottom row. The same shift applies to every animation,
## so a lunge still moves. No sprite file is edited: the frames are rebuilt in memory.

const SPRITES_DIR := "res://assets/sprites"
const FRAME_SIZE := 48
## Animation playback speed (display choice, not a balance value).
const FPS := 8.0

## C2 animation list. Only `idle` loops; `ko` holds its last frame (no loop).
const ANIMATIONS := ["idle", "attack", "cast", "hit", "ko"]
const LOOPING := ["idle"]

static var _cache := {}


## Frames of a monster, or `null` when it has no `idle` strip (the caller shows the
## placeholder). Missing optional animations are simply absent. Cached per path.
static func frames_for(monster_id: String, sprites_dir: String = SPRITES_DIR) -> SpriteFrames:
	var key := sprites_dir.path_join(monster_id)
	if _cache.has(key):
		return _cache[key]
	var frames := _build(monster_id, sprites_dir)
	_cache[key] = frames
	return frames


static func strip_path(monster_id: String, anim: String, sprites_dir: String = SPRITES_DIR) -> String:
	return sprites_dir.path_join("monster_%s_%s.png" % [monster_id, anim])


static func clear_cache() -> void:
	_cache.clear()


## How far the idle sprite of `monster_id` is moved to be centred with its feet on the bottom row
## (computed once). Zero without an idle strip or without a visible pixel.
static func offset_for(monster_id: String, sprites_dir: String = SPRITES_DIR) -> Vector2i:
	var path := strip_path(monster_id, "idle", sprites_dir)
	if not ResourceLoader.exists(path):
		return Vector2i.ZERO
	var strip: Texture2D = load(path)
	return _offset_of(strip.get_image())


## The shift that centres the opaque pixels of every frame of `strip` together.
static func _offset_of(strip: Image) -> Vector2i:
	var used := Rect2i()
	@warning_ignore("integer_division")
	for i in strip.get_width() / FRAME_SIZE:
		var frame := strip.get_region(Rect2i(i * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE))
		var rect := frame.get_used_rect()
		if rect.size != Vector2i.ZERO:
			used = rect if used.size == Vector2i.ZERO else used.merge(rect)
	if used.size == Vector2i.ZERO:
		return Vector2i.ZERO
	@warning_ignore("integer_division")
	return Vector2i((FRAME_SIZE - used.size.x) / 2 - used.position.x, FRAME_SIZE - used.end.y)


static func _build(monster_id: String, sprites_dir: String) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	var shift := offset_for(monster_id, sprites_dir)
	for anim in ANIMATIONS:
		var path := strip_path(monster_id, anim, sprites_dir)
		if not ResourceLoader.exists(path):
			continue
		var strip: Texture2D = load(path)
		var width := int(strip.get_width())
		if strip.get_height() != FRAME_SIZE or width == 0 or width % FRAME_SIZE != 0:
			push_warning("%s: expected a strip of %d×%d frames, got %d×%d; animation skipped"
				% [path, FRAME_SIZE, FRAME_SIZE, width, strip.get_height()])
			continue
		frames.add_animation(anim)
		frames.set_animation_speed(anim, FPS)
		frames.set_animation_loop(anim, anim in LOOPING)
		@warning_ignore("integer_division")
		var frame_count: int = width / FRAME_SIZE
		var image := strip.get_image()
		image.convert(Image.FORMAT_RGBA8)
		for i in frame_count:
			var frame := Image.create_empty(FRAME_SIZE, FRAME_SIZE, false, Image.FORMAT_RGBA8)
			frame.blit_rect(image, Rect2i(i * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE), shift)
			frames.add_frame(anim, ImageTexture.create_from_image(frame))
	return frames if frames.has_animation(&"idle") else null
