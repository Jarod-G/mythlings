class_name ConteurArt
extends RefCounted
## The one place that gives the picture of the Conteur for an animation and an outfit (#1017): the
## strips of `assets/sprites/storyteller/outfits/`. No screen loads them by itself. Display only.

const DIR := "res://assets/sprites/storyteller/outfits"
## Side of a frame of a strip, and the rows above its soles.
const FRAME := 64
const FEET_ROW := 62
const IDLE := "idle"
const WALK := "walk"
const TALK := "talk"
const JOY := "joy"
const WRITE := "write"
const FPS := {IDLE: 6.0, WALK: 10.0, TALK: 8.0, JOY: 10.0, WRITE: 6.0}

## () -> the outfit worn now; `main` sets it.
static var worn_source := Callable()


static func worn() -> String:
	return worn_source.call() if worn_source.is_valid() else PlayerState.BASE_OUTFIT


## The frames of `animation` in `outfit`. An animation with no picture keeps the outfit's idle one,
## never another outfit's; only an outfit with no picture at all shows the base one.
static func frames(outfit: String, animation: String) -> Array[Texture2D]:
	var path := "%s/%s_%s.png" % [DIR, outfit, animation]
	if not ResourceLoader.exists(path):
		path = "%s/%s_%s.png" % [DIR, outfit, IDLE]
	if not ResourceLoader.exists(path):
		path = "%s/%s_%s.png" % [DIR, PlayerState.BASE_OUTFIT, IDLE]
	var strip: Texture2D = load(path)
	var result: Array[Texture2D] = []
	for i in maxi(strip.get_width() / FRAME, 1):
		var atlas := AtlasTexture.new()
		atlas.atlas = strip
		atlas.region = Rect2(i * FRAME, 0, FRAME, FRAME)
		result.append(atlas)
	return result
