class_name RaceScenery
extends Control
## The course of the day (#731): its ground and crowd, full screen, the picture lifted so the lanes
## clear the panel. The crowd hops while cheering, not with reduced motion. Display only.

const ART := "res://assets/sprites/ambiance/race_%s.png"
## Screen pixels the picture is moved up.
const LIFT := 24.0
## Picture rows of the heads, and the width of one hopping group.
const CROWD := Rect2(0, 44, 180, 20)
const GROUP := 12.0
const HOP_BEAT := 6.0

var _picture: Texture2D
var _cheer := 0.0
var _time := 0.0


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func show_element(element: String) -> void:
	_picture = load(ART % element)
	queue_redraw()


## Keeps the crowd hopping for `seconds` (INF until the next call).
func cheer(seconds: float) -> void:
	_cheer = 0.0 if Motion.is_reduced() else seconds
	queue_redraw()


func is_cheering() -> bool:
	return _cheer > 0.0


## Where the top left of the 360x640 picture goes.
func origin() -> Vector2:
	return Vector2(roundf((size.x - 360.0) / 2.0), -LIFT)


func _process(delta: float) -> void:
	if _cheer <= 0.0 or not is_visible_in_tree():
		return
	_cheer -= delta
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _picture == null:
		return
	AmbiancePicture.cover(self, _picture, origin(), size)
	if _cheer <= 0.0:
		return
	for i in int(CROWD.size.x / GROUP):
		if (i + int(_time * HOP_BEAT)) % 2 == 0:
			var from := Rect2(i * GROUP, CROWD.position.y, GROUP, CROWD.size.y)
			# One picture pixel up.
			draw_texture_rect_region(_picture,
					Rect2(origin() + from.position * 2.0 + Vector2(0, -2), from.size * 2.0), from)
