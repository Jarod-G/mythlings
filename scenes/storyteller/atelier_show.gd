class_name AtelierShow
extends Control
## The craft show of the Atelier (#1000), under a second and a half: one hammer blow on the bench,
## sparks, the item jumps. A tap skips it; "Réduire les animations" gives no hammer, shake or spark.
## Display only: the core has already made the item.

signal finished

const RAISE_SECONDS := 0.3
const HIT_SECONDS := 0.15
const AFTER_SECONDS := 0.6
const SHAKE_PIXELS := 3.0
## The hammer of the Craft tool, four times its size, held at the end of its handle.
const HAMMER := 96.0
const GRIP := Vector2(84, 84)

var _playing := false
var _hammer := TextureRect.new()
var _tween: Tween


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_hammer.texture = UiIcons.texture("atelier_craft", 24)
	_hammer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hammer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hammer.size = Vector2(HAMMER, HAMMER)
	_hammer.pivot_offset = GRIP
	_hammer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_hammer)
	hide()


## `item` is struck on the bench, `scene` shakes.
func play(item: Control, scene: Control) -> void:
	_end_tween()
	if Motion.is_reduced():
		_playing = true
		skip()
		return
	_playing = true
	show()
	_hammer.show()
	_hammer.position = item.position + item.size / 2.0 + Vector2(72.0, -12.0) - GRIP
	_hammer.rotation_degrees = 0.0
	_tween = create_tween()
	_tween.tween_property(_hammer, "rotation_degrees", 35.0, RAISE_SECONDS)
	_tween.tween_property(_hammer, "rotation_degrees", -60.0, HIT_SECONDS).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_on_hit.bind(item, scene))
	_tween.tween_interval(AFTER_SECONDS)
	_tween.tween_callback(skip)


func skip() -> void:
	if not _playing:
		return
	_playing = false
	_end_tween()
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


func _on_hit(item: Control, scene: Control) -> void:
	var audio := AudioDirector.of(self)
	audio.play_sfx(&"hit")
	audio.play_sfx(&"capture")
	audio.vibrate(25)
	_hammer.hide()
	Motion.sparkle(item)
	Motion.jump(item)
	var rest := scene.position
	var shake := scene.create_tween()
	for offset: float in [SHAKE_PIXELS, -SHAKE_PIXELS, 0.0]:
		shake.tween_property(scene, "position:x", rest.x + offset, 0.04)
