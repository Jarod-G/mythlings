class_name AtelierShow
extends Control
## The craft show of the Atelier (#1000), under a second and a half: two hammer blows on the bench,
## sparks, a light behind the item, which jumps. A tap skips it; "Réduire les animations" gives no hammer, shake or spark.
## Display only: the core has already made the item.

signal finished

## The frames of the hammer strip and how long each stays: raised, pulled back, swung, landed, off.
const BLOW: Array = [[0, 0.1], [1, 0.12], [2, 0.06], [3, 0.09], [4, 0.09]]
## A light blow, then the strong one.
const BLOWS := 2
const AFTER_SECONDS := 0.75
const SHAKE_PIXELS := 3.0
const STRIPS := "res://assets/sprites/fx/fx_%s.png"
const FRAMES := 6
const SCALE_PX := 2
const HAMMER_FRAME := 48
const LIGHT_FRAME := 56
const LIGHT_SECONDS := 0.45
## The light behind the item waits for the big sparks to fall.
const GLOW_DELAY := 0.25

var _playing := false
var _hammer := _sprite("hammer", HAMMER_FRAME)
var _sparks := _sprite("forge_hit", LIGHT_FRAME)
## Behind the item, for as long as it is lit.
var _glow := _sprite("forge_done", LIGHT_FRAME)
var _tween: Tween


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_glow.show_behind_parent = true
	add_child(_sparks)
	add_child(_hammer)
	hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_glow) and not _glow.is_inside_tree():
		_glow.free()


static func _sprite(strip: String, side: int) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(STRIPS % strip)
	atlas.region = Rect2(0, 0, side, side)
	var sprite := TextureRect.new()
	sprite.texture = atlas
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.size = Vector2.ONE * side * SCALE_PX
	sprite.mouse_filter = MOUSE_FILTER_IGNORE
	sprite.hide()
	return sprite


static func _show_frame(frame: int, sprite: TextureRect) -> void:
	sprite.visible = frame < FRAMES
	if sprite.visible:
		var atlas: AtlasTexture = sprite.texture
		atlas.region.position.x = frame * atlas.region.size.x


## `item` is struck on the bench, `scene` shakes.
func play(item: Control, scene: Control) -> void:
	_end_tween()
	if Motion.is_reduced():
		_playing = true
		skip()
		return
	_playing = true
	show()
	# The strips stand on their last row: the blow lands a little under the middle of the item.
	var struck := item.position + item.size * Vector2(0.5, 0.75)
	for sprite: TextureRect in [_hammer, _sparks]:
		sprite.position = (struck - sprite.size * Vector2(0.5, 1.0)).round()
	if _glow.get_parent() != item:
		if _glow.get_parent():
			_glow.get_parent().remove_child(_glow)
		item.add_child(_glow, false, INTERNAL_MODE_BACK)
	_glow.position = (Vector2(item.size.x / 2.0, item.size.y) \
			- _glow.size * Vector2(0.5, 1.0)).round()
	_tween = create_tween()
	for blow in BLOWS:
		for step: Array in BLOW:
			_tween.tween_callback(_show_frame.bind(step[0], _hammer))
			if step[0] == 3:
				_tween.tween_callback(_on_hit.bind(item, scene, blow == BLOWS - 1))
			_tween.tween_interval(step[1])
	_tween.tween_callback(_hammer.hide)
	_tween.tween_interval(AFTER_SECONDS)
	_tween.tween_callback(skip)


func skip() -> void:
	if not _playing:
		return
	_playing = false
	_end_tween()
	for sprite: TextureRect in [_hammer, _sparks, _glow]:
		sprite.hide()
	hide()
	finished.emit()


func is_playing() -> bool:
	return _playing


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		skip()
		accept_event()


func _end_tween() -> void:
	if _tween:
		_tween.kill()


func _on_hit(item: Control, scene: Control, last: bool) -> void:
	var audio := AudioDirector.of(self)
	audio.play_sfx(&"hit")
	audio.vibrate(25 if last else 10)
	_run(_sparks)
	if not last:
		return
	audio.play_sfx(&"capture")
	_run(_glow, GLOW_DELAY)
	Motion.jump(item)
	var rest := scene.position
	var shake := scene.create_tween()
	for offset: float in [SHAKE_PIXELS, -SHAKE_PIXELS, 0.0]:
		shake.tween_property(scene, "position:x", rest.x + offset, 0.04)


## Plays a light strip once, after `delay`. Skipped with the show: `skip` hides it, then it ends.
func _run(sprite: TextureRect, delay := 0.0) -> void:
	var tween := sprite.create_tween()
	tween.tween_interval(delay)
	tween.tween_method(func(at: float) -> void:
		_show_frame(int(at) if _playing else FRAMES, sprite), 0.0, float(FRAMES),
			LIGHT_SECONDS)
