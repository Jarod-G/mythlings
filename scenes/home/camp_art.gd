class_name CampArt
extends RefCounted
## The pictures of the camp (#857): the ground, the fire and the sleeping stone giant that is the house, 21 stages in a 7 x 3 sheet,
## one pair per hour of the day (#869), drawn at twice their size. Positions are in picture pixels. Display only.

const SCALE := 2.0
const GROUND := "res://assets/sprites/ambiance/home_camp_%s.png"
const HOUSE := "res://assets/sprites/ambiance/home_house_%s.png"
const GROUND_SIZE := Vector2(180, 320)
const FRAME := Vector2(180, 136)
const COLUMNS := 7
## Where the house frame goes on the ground picture. Its sheets are cut where the board stands: the
## board is painted on the ground, and in front of the bush of the giant.
const HOUSE_AT := Vector2(0, 38)
## The fire: three flames, then the embers.
const FIRE := preload("res://assets/sprites/ambiance/camp_fire.png")
const FIRE_FRAME := Vector2(56, 56)
const FIRE_AT := Vector2(62, 159)
const FLAMES: Array[int] = [0, 1, 2, 1]
const FLAMES_PER_SECOND := 7.0
const LOW := 2
const EMBERS := 3

## The hour of the phone, 0 to 23; tests set their own.
static var clock := system_hour
static var _hours: CampHours


static func system_hour() -> int:
	return Time.get_time_dict_from_system()["hour"]


## The id of the pictures of this hour.
static func current_hour() -> String:
	if _hours == null:
		_hours = CampHours.load_from(DataLoader.new())
	return _hours.at(clock.call())


static func ground_of(hour: String) -> Texture2D:
	return load(GROUND % hour)


## The house sheet of the same hour as the ground: its glows are mixed with that sky.
static func house_of(hour: String) -> Texture2D:
	return load(HOUSE % hour)


## The part of the house sheet of stage `frame` (from 0).
static func frame_rect(frame: int) -> Rect2:
	return Rect2(Vector2(frame % COLUMNS, frame / COLUMNS) * FRAME, FRAME)


## Draws the ground with the house of `frame` on `canvas`, the picture's top left at `at`.
static func draw(canvas: CanvasItem, ground: Texture2D, house: Texture2D, frame: int,
		at := Vector2.ZERO, alpha := 1.0) -> void:
	canvas.draw_texture_rect(ground, Rect2(at, GROUND_SIZE * SCALE), false, Color(1, 1, 1, alpha))
	draw_house(canvas, house, frame, at, alpha)


## The flame shown at `time`; the straight one when still.
static func flame_at(time: float) -> int:
	return FLAMES[(int(time * FLAMES_PER_SECOND) + 1) % FLAMES.size()]


static func draw_fire(canvas: CanvasItem, flame: int, at := Vector2.ZERO) -> void:
	canvas.draw_texture_rect_region(FIRE, Rect2(at + FIRE_AT * SCALE, FIRE_FRAME * SCALE),
			Rect2(Vector2(flame * FIRE_FRAME.x, 0), FIRE_FRAME))


static func draw_house(canvas: CanvasItem, house: Texture2D, frame: int, at := Vector2.ZERO,
		alpha := 1.0) -> void:
	canvas.draw_texture_rect_region(house, Rect2(at + HOUSE_AT * SCALE, FRAME * SCALE),
			frame_rect(frame), Color(1, 1, 1, alpha))
