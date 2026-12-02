class_name SwipeTabs
extends RefCounted
## Reads a horizontal swipe on a tab screen (E10-39): far enough (a quarter of the width) or fast
## enough, and more sideways than up. Says which way to go; the owner decides if it may. No node.

const MIN_SHARE := 0.25
## A shorter move is never a swipe, however fast.
const FLING_MIN := 40.0
const FLING_SPEED := 700.0
## How much of the move may be vertical.
const MAX_SLOPE := 0.6

var _from := Vector2.ZERO
var _since := 0
var _active := false


## A finger or button went down at `at`, `msec` on the clock.
func begin(at: Vector2, msec: int) -> void:
	_from = at
	_since = msec
	_active = true


## Forgets the move: a drag started, a popup opened.
func cancel() -> void:
	_active = false


func is_active() -> bool:
	return _active


## The finger came up at `at` on a screen `width` wide: 1 for a swipe to the left (next tab), -1 for
## a swipe to the right (previous one), 0 for anything else.
func end(at: Vector2, msec: int, width: float) -> int:
	if not _active:
		return 0
	_active = false
	var move := at - _from
	if absf(move.y) > absf(move.x) * MAX_SLOPE:
		return 0
	var seconds := maxf((msec - _since) / 1000.0, 0.001)
	var far := absf(move.x) >= width * MIN_SHARE
	var fast := absf(move.x) >= FLING_MIN and absf(move.x) / seconds >= FLING_SPEED
	if not (far or fast):
		return 0
	return 1 if move.x < 0.0 else -1
