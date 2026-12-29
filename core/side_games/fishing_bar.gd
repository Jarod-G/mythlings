class_name FishingBar
extends RefCounted
## The fight after a strike (#994): the marker falls, a tap pushes it up, the catch gauge fills while
## it is in the zone and drains outside. Positions are shares of the bar, 0 at the bottom. Stepped by
## a fixed time and its zone path drawn from a seed, so the same taps give the same fight. The values
## are `economy.csv` `fishing_bar_*`.

enum Result { NONE, WON, LOST }

const STEP := 1.0 / 60.0
## The zone never touches the floor: a marker left there does not score.
const FLOOR_GAP := 0.06

var _rng: Rng
var _gravity := 0.0
var _push := 0.0
var _size := 0.0
var _speed := 0.0
var _fill := 0.0  # gauge a second in the zone
var _drain := 0.0  # gauge a second out of it
var _grace := 0.0
var _center := 0.5
var _target := 0.5
var _marker := 0.5
var _velocity := 0.0
var _gauge := 0.0
var _time := 0.0
var _left_over := 0.0
var _result := Result.NONE


## `values`: {gravity, push, zone, hold, speed, drain, start, grace}, the zone already widened.
func _init(values: Dictionary, seed_value: int) -> void:
	_rng = Rng.new(seed_value)
	_gravity = values["gravity"]
	_push = values["push"]
	_size = values["zone"]
	_speed = values["speed"]
	_fill = 1.0 / values["hold"]
	_drain = values["drain"] / values["hold"]
	_gauge = values["start"]
	_grace = values["grace"]
	_center = _somewhere()
	_target = _somewhere()
	_marker = _center


func tap() -> void:
	if _result == Result.NONE:
		_velocity = _push


## Takes the fixed steps that fit in `seconds` more.
func advance(seconds: float) -> void:
	_left_over += seconds
	while _left_over >= STEP and _result == Result.NONE:
		_left_over -= STEP
		step()


func step() -> void:
	if _result != Result.NONE:
		return
	_time += STEP
	_velocity -= _gravity * STEP
	_marker += _velocity * STEP
	if _marker <= 0.0 or _marker >= 1.0:
		_marker = clampf(_marker, 0.0, 1.0)
		_velocity = 0.0
	if _speed > 0.0:
		_center = move_toward(_center, _target, _speed * STEP)
		if is_equal_approx(_center, _target):
			_target = _somewhere()
	if in_zone():
		_gauge += _fill * STEP
	elif _time > _grace:
		_gauge -= _drain * STEP
	_gauge = clampf(_gauge, 0.0, 1.0)
	if _gauge >= 1.0:
		_result = Result.WON
	elif _gauge <= 0.0:
		_result = Result.LOST


func result() -> Result:
	return _result


func marker() -> float:
	return _marker


func velocity() -> float:
	return _velocity


func zone_center() -> float:
	return _center


func zone_size() -> float:
	return _size


func gauge() -> float:
	return _gauge


func in_zone() -> bool:
	return absf(_marker - _center) <= _size / 2.0


func _somewhere() -> float:
	var low := _size / 2.0 + FLOOR_GAP
	return low + _rng.next_float() * maxf(1.0 - _size / 2.0 - low, 0.0)
