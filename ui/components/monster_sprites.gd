class_name MonsterSprites
extends RefCounted
## Turns `assets/sprites/monster_<id>_<anim>.png` strips into a `SpriteFrames`, at runtime,
## with no manual import step (contract C2: horizontal strips of 48×48 frames).
## See assets/sprites/README.md. Display only.
##
## E10-54, #631: each frame is placed by the visible pixels of the first idle frame, not by its
## 48x48 cell: centred on column 24 with the feet on the ground line (row 44), `hover_px`
## (`monsters.csv`) above it for the ones meant to float. The same shift for every animation, so a
## lunge still moves. No sprite file is edited: rebuilt in memory.

const SPRITES_DIR := "res://assets/sprites"
const FRAME_SIZE := 48
## Just under the lowest row of a standing monster (row 44).
const GROUND := 45
## Empty rows of a placed frame under that line.
const FEET_GAP := FRAME_SIZE - GROUND
## Animation playback speed (display choice, not a balance value).
const FPS := 8.0

## C2 animation list. Only `idle` loops; `ko` holds its last frame (no loop).
const ANIMATIONS := ["idle", "attack", "cast", "hit", "ko"]
const LOOPING := ["idle"]

static var _cache := {}
static var _portraits := {}
static var _hover := {}  # monster id -> hover_px, read once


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
	_portraits.clear()


## How high above the ground line `monster_id` floats, in pixels of its frame.
static func hover_of(monster_id: String) -> int:
	if _hover.is_empty():
		var rows := DataLoader.new().load_table("monsters")
		for id: String in rows:
			_hover[id] = rows[id]["hover_px"]
	return _hover.get(monster_id, 0)


## How far the sprite of `monster_id` is moved in its frame (computed once per texture). Zero
## without an idle strip or without a visible pixel.
static func offset_for(monster_id: String, sprites_dir: String = SPRITES_DIR) -> Vector2i:
	var path := strip_path(monster_id, "idle", sprites_dir)
	if not ResourceLoader.exists(path):
		return Vector2i.ZERO
	var strip: Texture2D = load(path)
	return _offset_of(strip.get_image(), hover_of(monster_id))


## The shift that puts the visible pixels of the first frame of `strip` on the ground line (`hover`
## above it) and centres them, or centres them both ways with `centred`. It never pushes a tall
## drawing out of the top of the frame.
static func _offset_of(strip: Image, hover := 0, centred := false) -> Vector2i:
	var used := strip.get_region(Rect2i(0, 0, FRAME_SIZE, FRAME_SIZE)).get_used_rect()
	if used.size == Vector2i.ZERO:
		return Vector2i.ZERO
	@warning_ignore("integer_division")
	var x := (FRAME_SIZE - used.size.x) / 2 - used.position.x
	@warning_ignore("integer_division")
	var y := (FRAME_SIZE - used.size.y) / 2 - used.position.y if centred \
			else maxi(GROUND - hover - used.end.y, -used.position.y)
	return Vector2i(x, y)


## The first idle frame of `monster_id` placed like in `frames_for`, for portraits; `centred` both
## ways for a round picture (avatars). Null without an idle strip. Cached.
static func portrait_texture(monster_id: String, sprites_dir: String = SPRITES_DIR,
		centred := false) -> Texture2D:
	var key := sprites_dir.path_join(monster_id) + str(centred)
	if _portraits.has(key):
		return _portraits[key]
	var texture: Texture2D = null
	var path := strip_path(monster_id, "idle", sprites_dir)
	if ResourceLoader.exists(path):
		var strip: Texture2D = load(path)
		var image := strip.get_image()
		image.convert(Image.FORMAT_RGBA8)
		if strip.get_height() == FRAME_SIZE and image.get_width() % FRAME_SIZE == 0:
			var frame := Image.create_empty(FRAME_SIZE, FRAME_SIZE, false, Image.FORMAT_RGBA8)
			frame.blit_rect(image, Rect2i(0, 0, FRAME_SIZE, FRAME_SIZE), _offset_of(image, hover_of(monster_id), centred))
			texture = ImageTexture.create_from_image(frame)
	_portraits[key] = texture
	return texture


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
