class_name CampPicture
extends Control
## The house of a Storyteller's camp, a cut of the Home picture (#857), for the profiles. As wide as
## the control, standing on its bottom edge. Display only.

## The cut, in picture pixels: the whole house of the last stage, its roots near the bottom.
const CUT := Rect2(0, 44, 180, 120)

## Fades the bottom of the cut into the screen background (a banner).
var fade_bottom := false

var _frame := 0
var _fade := GradientTexture2D.new()
var _ground: Texture2D
var _house: Texture2D
var _hour := ""


func _init() -> void:
	_fade.gradient = Gradient.new()
	_fade.gradient.colors = PackedColorArray([Color(ScreenBanner.BACKGROUND, 0.0),
			ScreenBanner.BACKGROUND])
	_fade.gradient.offsets = PackedFloat32Array([0.0, 1.0])
	_fade.fill_to = Vector2(0, 1)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## Hidden, it lets its pictures go: only those of the hour stay loaded.
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if is_visible_in_tree():
			queue_redraw()
		else:
			_ground = null
			_house = null


func show_frame(frame: int) -> void:
	_frame = frame
	queue_redraw()


func get_frame() -> int:
	return _frame


## The hour of the pictures last drawn, "" before.
func get_hour() -> String:
	return _hour


func _draw() -> void:
	var hour := CampArt.current_hour()
	if _ground == null or hour != _hour:
		_hour = hour
		_ground = CampArt.ground_of(hour)
		_house = CampArt.house_of(hour)
	var factor := size.x / CUT.size.x
	var target := Rect2(Vector2(0, size.y - CUT.size.y * factor), CUT.size * factor)
	draw_texture_rect_region(_ground, target, CUT)
	var frame := CampArt.frame_rect(_frame)
	var shared := CUT.intersection(Rect2(CampArt.HOUSE_AT, CampArt.FRAME))
	draw_texture_rect_region(_house,
			Rect2(target.position + (shared.position - CUT.position) * factor, shared.size * factor),
			Rect2(frame.position + shared.position - CampArt.HOUSE_AT, shared.size))
	if fade_bottom:
		var height := ScreenBanner.FADE
		draw_texture_rect(_fade, Rect2(0, target.end.y - height, size.x, height), false)
