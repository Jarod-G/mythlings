class_name HomeSleep
extends Control
## The camp at night (#955): the team sleeps around the fire, but one that watches it, a different
## one each night. A tap (`HomePetting`) wakes a sleeper for a few seconds. Picture only: nothing
## is saved or won. Breathing and tint go on the monster's body, so petting keeps the sprite.

const NIGHT := "night"
const WAKE_SECONDS := 4.0
const BREATH_SECONDS := 3.2
const BREATH := 0.05
## The sleeper's idle animation, slowed down.
const DOZE_SPEED := 0.3
## Away from the fire's light.
const TINT := Color(0.66, 0.68, 0.86)
const Z_SECONDS := 2.4
const Z_PER_SLEEPER := 2
const Z_RISE := 22.0
## From the feet to where the "z" leave the head.
const Z_FROM := Vector2(16, -62)
const Z_GLYPH := ["11111", "00010", "00100", "01000", "11111"]
const Z_COLOR := Color("dfe6ff")

## Which night it is, the same from the evening to the next morning; tests set their own.
static var night_clock := system_night

var _backdrop: HomeBackdrop
var _time := 0.0
var _sleepers: Array[int] = []
## Monster (team order) -> seconds it stays awake.
var _awake := {}


static func system_night() -> int:
	var bias: int = Time.get_time_zone_from_system()["bias"]
	# Shifted by half a day: the number changes at noon, never in the middle of a night.
	return floori((Time.get_unix_time_from_system() + bias * 60 + 43200) / 86400.0)


func _init(backdrop: HomeBackdrop) -> void:
	_backdrop = backdrop
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		advance(delta)


## A sleeper opens its eyes; it dozes off again after `WAKE_SECONDS`.
func wake(index: int) -> void:
	if index in _sleepers or _awake.has(index):
		_awake[index] = WAKE_SECONDS
		advance(0.0)


func is_asleep(index: int) -> bool:
	return index in _sleepers


## The monster (team order) that watches the fire tonight, -1 by day or alone.
func watcher() -> int:
	var size_of_team := _backdrop.get_bodies().size()
	if _backdrop.get_hour() != NIGHT or size_of_team < 2:
		return -1
	return posmod(night_clock.call(), size_of_team)


func advance(delta: float) -> void:
	_time += delta
	for index: int in _awake.keys():
		_awake[index] -= delta
		if _awake[index] <= 0.0:
			_awake.erase(index)
	var bodies := _backdrop.get_bodies()
	var watching := watcher()
	var had_sleepers := not _sleepers.is_empty()
	_sleepers.clear()
	for i in bodies.size():
		var asleep := _backdrop.get_hour() == NIGHT and i != watching and not _awake.has(i)
		if asleep:
			_sleepers.append(i)
		_pose(bodies[i], i, asleep)
	_backdrop.set_resting(_sleepers)
	if had_sleepers or not _sleepers.is_empty():
		queue_redraw()


func _pose(body: Control, index: int, asleep: bool) -> void:
	var breath := 0.0
	if asleep and not Motion.is_reduced():
		breath = sin(TAU * _time / BREATH_SECONDS + index * 1.3) * BREATH
	body.scale = Vector2(1.0 + breath * 0.5, 1.0 - breath)
	body.modulate = TINT if asleep else Color.WHITE
	if body.get_child_count() > 0:
		(body.get_child(0) as AnimatedSprite2D).speed_scale = DOZE_SPEED if asleep else 1.0


func _draw() -> void:
	var bodies := _backdrop.get_bodies()
	for i in _sleepers:
		if i >= bodies.size():
			continue
		var from := bodies[i].position + Z_FROM
		if Motion.is_reduced():
			_draw_z(from + Vector2(4, -10), 2.0, 1.0)
			continue
		for n in Z_PER_SLEEPER:
			var share := fposmod(_time / Z_SECONDS + n / float(Z_PER_SLEEPER) + i * 0.17, 1.0)
			_draw_z(from + Vector2(sin(share * TAU) * 3.0 + share * 8.0, -share * Z_RISE),
					1.5 + roundf(share * 2.0) * 0.5, 1.0 - share * share)


func _draw_z(at: Vector2, pixel: float, alpha: float) -> void:
	for y in Z_GLYPH.size():
		for x in Z_GLYPH[y].length():
			if Z_GLYPH[y][x] == "1":
				draw_rect(Rect2(at.round() + Vector2(x, y) * pixel, Vector2(pixel, pixel)),
						Color(Z_COLOR, alpha))
