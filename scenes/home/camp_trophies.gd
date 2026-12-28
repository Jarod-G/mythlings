class_name CampTrophies
extends Control
## The shelf of the Guardians' trophies (#870, #965): one per region whose last Guardian is beaten,
## nothing for the others. A tap picks the nearest. Display only.

signal picked(region: String)

const SHEET := preload("res://assets/sprites/ambiance/home_trophies.png")
const FRAME := Vector2(24, 34)
## The base of a frame, the order of the regions in the sheet and on the shelf.
const BASE := Vector2(12, 33)
const REGIONS: Array[String] = ["amber_dunes", "deep_archipelago", "forest_lanterns",
		"granite_forges"]
## One place on the shelf, the room over it for the fall, the board under it.
const SLOT := 56.0
const HEADROOM := 16.0
const BOARD_HEIGHT := 8.0
const BOARD := Color("8a5a34")
const DROP_HEIGHT := 40.0
const DROP_SECONDS := 0.45
const PUFF_SECONDS := 0.35
const DUST := Color(0.9, 0.85, 0.7, 0.8)

var _shown: Array[String] = []
## Region -> seconds since it started to drop.
var _drops := {}


func _init() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(SLOT * REGIONS.size(),
			HEADROOM + FRAME.y * CampArt.SCALE + BOARD_HEIGHT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)


func show_regions(regions: Array) -> void:
	_shown.assign(regions.filter(func(region: String) -> bool: return REGIONS.has(region)))
	queue_redraw()


func get_regions() -> Array[String]:
	return _shown.duplicate()


## Lets `region` fall on its stump.
func drop(region: String) -> void:
	_drops[region] = 0.0
	set_process(true)


func is_dropping(region: String) -> bool:
	return _drops.has(region) and _drops[region] < DROP_SECONDS


## Where `region` stands, here: the shelf is centred, each region keeps its place.
func rect_of(region: String) -> Rect2:
	var size_of := FRAME * CampArt.SCALE
	var left := (size.x - SLOT * REGIONS.size()) / 2.0
	return Rect2(Vector2(left + REGIONS.find(region) * SLOT + (SLOT - size_of.x) / 2.0, HEADROOM),
			size_of)


## The trophy shown at `at` with the nearest centre, "" when none is there.
func region_at(at: Vector2) -> String:
	var best := ""
	for region in _shown:
		var rect := rect_of(region)
		if rect.has_point(at) and (best == ""
				or at.distance_to(rect.get_center()) < at.distance_to(rect_of(best).get_center())):
			best = region
	return best


func _has_point(point: Vector2) -> bool:
	return region_at(point) != ""


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var region := region_at(click.position)
		if region != "":
			picked.emit(region)
			accept_event()


func _process(delta: float) -> void:
	for region: String in _drops.keys():
		_drops[region] += delta
		if _drops[region] >= DROP_SECONDS + PUFF_SECONDS:
			_drops.erase(region)
	set_process(not _drops.is_empty())
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, HEADROOM + FRAME.y * CampArt.SCALE, size.x, BOARD_HEIGHT), BOARD)
	for region in _shown:
		var rect := rect_of(region)
		var age: float = _drops.get(region, DROP_SECONDS + PUFF_SECONDS)
		var fall := clampf(age / DROP_SECONDS, 0.0, 1.0)
		rect.position.y -= roundf(DROP_HEIGHT * (1.0 - fall * fall))
		draw_texture_rect_region(SHEET, rect,
				Rect2(Vector2(REGIONS.find(region) * FRAME.x, 0), FRAME))
		if age >= DROP_SECONDS and age < DROP_SECONDS + PUFF_SECONDS:
			var spread := (age - DROP_SECONDS) / PUFF_SECONDS
			var foot := rect_of(region).position + BASE * CampArt.SCALE
			var colour := Color(DUST, DUST.a * (1.0 - spread))
			for side: float in [-1.0, -0.5, 0.5, 1.0]:
				draw_circle(foot + Vector2(side * (12.0 + 16.0 * spread), -6.0 * absf(side) * spread),
						4.0 - 2.0 * spread, colour)
