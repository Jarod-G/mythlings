class_name MonsterSprites
extends RefCounted
## Turns `assets/sprites/monster_<id>_<anim>.png` strips into a `SpriteFrames`, at runtime,
## with no manual import step (contract C2: horizontal strips of 48×48 frames).
## See assets/sprites/README.md. Display only.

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


static func _build(monster_id: String, sprites_dir: String) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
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
		for i in frame_count:
			var frame := AtlasTexture.new()
			frame.atlas = strip
			frame.region = Rect2(i * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
			frames.add_frame(anim, frame)
	return frames if frames.has_animation(&"idle") else null
