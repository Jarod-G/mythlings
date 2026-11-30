class_name FlashBudget
extends RefCounted
## Keeps the fight safe for photosensitive players (E10-20b): whatever happens on screen, at most
## `MAX_FLASHES` flashes start within any second (WCAG 2.3.1), and none with "reduce motion" on.
## Every bright change of the replay asks here first. Display only.

const MAX_FLASHES := 3
const WINDOW_MSEC := 1000
## Changes this close show as one flash.
const SAME_FLASH_MSEC := 20

## Milliseconds now (tests set their own).
var clock: Callable = Time.get_ticks_msec

var _starts: Array[int] = []  # when each granted flash shows, sorted


## Whether a flash may show in `delay` seconds; it is counted if so.
func allow(delay: float = 0.0) -> bool:
	if Motion.is_reduced():
		return false
	var now: int = clock.call()
	_starts = _starts.filter(func(start: int) -> bool: return start > now - WINDOW_MSEC)
	var at := now + roundi(delay * 1000.0)
	for start in _starts:
		if absi(start - at) <= SAME_FLASH_MSEC:
			return true
	var starts := _starts.duplicate()
	starts.insert(starts.bsearch(at), at)
	for i in starts.size() - MAX_FLASHES:
		if starts[i + MAX_FLASHES] - starts[i] < WINDOW_MSEC:
			return false
	_starts = starts
	return true
