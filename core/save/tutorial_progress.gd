class_name TutorialProgress
extends RefCounted
## Where the first-launch tutorial is (E10-7) and which first-time hints were read, kept in its own
## file (not in PlayerState, contract C3). The screens report what is shown; this says which line
## goes with it.

## The guided steps in order, each named after its screen. The last one shows on Home and points to
## the team tab.
const STEPS: Array[String] = ["home", "level", "placement", "fight", "result", "team"]
## Screens with a one-time hint of their own.
const HINTS: Array[String] = ["grimoire", "well", "echo", "titan"]
const DEFAULT_PATH := "user://tutorial.cfg"
const SECTION := "tutorial"

var _path: String
var _step := 0
var _done := false
var _read := PackedStringArray()


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path
	var config := ConfigFile.new()
	if config.load(_path) != OK:
		return
	_step = clampi(int(config.get_value(SECTION, "step", 0)), 0, STEPS.size() - 1)
	_done = bool(config.get_value(SECTION, "done", false))
	_read = PackedStringArray(config.get_value(SECTION, "hints", []))


func is_done() -> bool:
	return _done


## Call at launch: a player who already won a fight and never saw a step does not need the guide.
func begin(has_won: bool) -> void:
	if has_won and _step == 0 and not _done:
		finish()


## The step or hint to show now that `screen` is up, "" for none. Reaching the screen of a later
## step moves on to it; opening the team after the first result ends the guide.
func visit(screen: String) -> String:
	if screen in HINTS:
		return "" if screen in _read else screen
	if _done:
		return ""
	var result := STEPS.find("result")
	if screen == "team":
		if _step >= result:
			finish()
		return ""
	if screen == "home" and _step >= result:
		_advance(STEPS.find("team"))
		return "team"
	var index := STEPS.find(screen)
	# After the first result, the earlier screens need no more explaining.
	if index < 0 or (_step >= result and index < _step):
		return ""
	_advance(maxi(index, _step))
	return screen


## Ends the guided steps for good: completed or skipped.
func finish() -> void:
	if not _done:
		_done = true
		_write()


func dismiss_hint(hint: String) -> void:
	if hint in HINTS and not hint in _read:
		_read.append(hint)
		_write()


func _advance(step: int) -> void:
	if step != _step:
		_step = step
		_write()


func _write() -> void:
	var config := ConfigFile.new()
	config.set_value(SECTION, "step", _step)
	config.set_value(SECTION, "done", _done)
	config.set_value(SECTION, "hints", Array(_read))
	if config.save(_path) != OK:
		push_warning("tutorial: cannot write %s" % _path)
