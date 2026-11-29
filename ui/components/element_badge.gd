@tool
class_name ElementBadge
extends Control
## Element placeholder: a frame whose shape AND color depend on the element, with the
## element's 16×16 icon inside. Never color alone (GDD §8): shape and icon carry it too.
## Display only.

const ICON_PATH := "res://assets/sprites/icon_element_%s.png"
const BORDER_WIDTH := 2.0
## How much of the element color tints the inside of the frame.
const FILL_TINT := 0.35

## Frame shape per element id (contract C2).
const SHAPES := {
	"flame": "triangle",
	"tide": "circle",
	"sylve": "pentagon",
	"rock": "square",
	"storm": "diamond",
	"frost": "hexagon",
	"light": "star",
	"mist": "shield",
}

@export var element_id := "":
	set(value):
		element_id = value
		_icon = _load_icon(value)
		queue_redraw()

var _icon: Texture2D


func _init() -> void:
	custom_minimum_size = Vector2(48, 48)


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size).grow(-BORDER_WIDTH)
	var points := shape_points(SHAPES.get(element_id, "square"), rect)
	var color := UiPalette.element(element_id)
	draw_colored_polygon(points, UiPalette.PANEL.lerp(color, FILL_TINT))
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, color, BORDER_WIDTH)
	if _icon:
		var center := icon_center(SHAPES.get(element_id, "square"), rect)
		draw_texture(_icon, (center - _icon.get_size() / 2.0).round())


## The element's icon for the bottom left corner of a sprite, so that the element of a monster
## stays readable without its badge.
static func make_corner_icon(id: String) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = _load_icon(id)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE)
	return icon


## Polygon of a frame shape, fitted in `rect`.
static func shape_points(shape: String, rect: Rect2) -> PackedVector2Array:
	var unit: PackedVector2Array
	match shape:
		"triangle":
			unit = [Vector2(0.5, 0), Vector2(1, 1), Vector2(0, 1)]
		"circle":
			unit = _regular(24, 0.0)
		"pentagon":
			unit = _regular(5, -PI / 2)
		"diamond":
			unit = [Vector2(0.5, 0), Vector2(1, 0.5), Vector2(0.5, 1), Vector2(0, 0.5)]
		"hexagon":
			unit = _regular(6, 0.0)
		"star":
			unit = _star(8, 0.78)
		"shield":
			unit = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.55), Vector2(0.5, 1), Vector2(0, 0.55)]
		_:
			unit = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var points := PackedVector2Array()
	for p in unit:
		points.append(rect.position + p * rect.size)
	return points


## Where the icon goes inside a shape (the triangle and the shield are not centered).
static func icon_center(shape: String, rect: Rect2) -> Vector2:
	var offset := Vector2(0.5, 0.5)
	match shape:
		"triangle":
			offset = Vector2(0.5, 0.64)
		"shield":
			offset = Vector2(0.5, 0.42)
	return rect.position + offset * rect.size


static func _regular(sides: int, start_angle: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in sides:
		var angle := start_angle + TAU * i / sides
		points.append(Vector2(0.5, 0.5) + 0.5 * Vector2(cos(angle), sin(angle)))
	return points


static func _star(tips: int, inner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in tips * 2:
		var angle := -PI / 2 + PI * i / tips
		var radius := 0.5 if i % 2 == 0 else 0.5 * inner
		points.append(Vector2(0.5, 0.5) + radius * Vector2(cos(angle), sin(angle)))
	return points


static func _load_icon(id: String) -> Texture2D:
	var path := ICON_PATH % id
	return load(path) if ResourceLoader.exists(path) else null
