class_name LevelPath
extends Control
## The levels of a region on its illustrated map (#805): the region's picture twice, ten levels a
## picture along its drawn path, the first at the bottom. It places the `LevelCell` children in
## order. Display only.

const MAPS := {
	"amber_dunes": "res://assets/sprites/ambiance/map_dunes.png",
	"deep_archipelago": "res://assets/sprites/ambiance/map_isles.png",
	"forest_lanterns": "res://assets/sprites/ambiance/map_forest.png",
	"granite_forges": "res://assets/sprites/ambiance/map_forges.png",
}
## The level points of a picture, in picture pixels, first level first
## (`docs/art/ambiance/README.md`).
const POINTS: Array[Vector2] = [Vector2(92, 286), Vector2(136, 262), Vector2(104, 236),
		Vector2(52, 220), Vector2(44, 186), Vector2(88, 166), Vector2(134, 150), Vector2(128, 114),
		Vector2(82, 98), Vector2(90, 56)]
const PICTURE := Vector2(360, 640)
const SCALE := 2.0
## Where the lower picture starts: its sky hides under the upper one, the gate of level 10 stays.
const JOIN := 568.0
## The bottom of the upper picture fades over the lower one, in this many steps.
const FADE := 40.0
const FADE_STEPS := 8
## Roughly the height between two levels.
const ROW := 84.0

var _cells: Array[LevelCell] = []
var _art: Texture2D


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	custom_minimum_size.y = JOIN + PICTURE.y
	resized.connect(place)


## No picture and no level: the region is in the Mist.
func clear() -> void:
	_art = null
	show_cells([] as Array[LevelCell])
	queue_redraw()


func set_region(region: String) -> void:
	_art = load(MAPS[region])
	queue_redraw()


func get_art() -> String:
	return _art.resource_path if _art else ""


## Replaces the levels, in play order.
func show_cells(cells: Array[LevelCell]) -> void:
	for cell in _cells:
		remove_child(cell)
		cell.queue_free()
	_cells = cells
	for cell in _cells:
		add_child(cell)
	place()


## The middle of the level at `index`, in the path.
func centre_of(index: int) -> Vector2:
	var point := POINTS[index % POINTS.size()] * SCALE
	# The first ten on the lower picture.
	var top := JOIN if index < POINTS.size() else 0.0
	return Vector2(point.x + roundf((size.x - PICTURE.x) / 2.0), point.y + top)


## Puts each cell on its point; again once a cell changed its size.
func place() -> void:
	for i in _cells.size():
		var cell := _cells[i]
		cell.size = cell.custom_minimum_size
		cell.position = (centre_of(i) - cell.centre()).round()
	queue_redraw()


func _draw() -> void:
	if _art == null:
		return
	var left := roundf((size.x - PICTURE.x) / 2.0)
	draw_texture_rect(_art, Rect2(Vector2(left, JOIN), PICTURE), false)
	var solid := PICTURE.y - FADE
	draw_texture_rect_region(_art, Rect2(left, 0, PICTURE.x, solid),
			Rect2(0, 0, PICTURE.x / SCALE, solid / SCALE))
	var step := FADE / FADE_STEPS
	for i in FADE_STEPS:
		var from := solid + i * step
		draw_texture_rect_region(_art, Rect2(left, from, PICTURE.x, step),
				Rect2(0, from / SCALE, PICTURE.x / SCALE, step / SCALE),
				Color(1, 1, 1, 1.0 - (i + 1.0) / (FADE_STEPS + 1)))
