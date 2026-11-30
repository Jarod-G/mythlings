class_name TutorialProgress
extends RefCounted
## Where the player is in each tutorial of `Tutorials` (E10-7, E12-1), kept in its own file (not in
## PlayerState, contract C3). The screens report what is shown; this says which step goes with it.
##
## A tutorial moves forward when the screen of a later step shows, never past a step that points
## at nothing (it has to be seen first). Until such a step is reached, the lines already read show
## again on their screen. Its last step ends on "next", or, when it points at a tab
## ("nav_<screen>"), once that screen shows.

## The first-launch tutorial.
const FIRST := "first_session"
const DEFAULT_PATH := "user://tutorial.cfg"
const SECTION := "progress"
## Saved in place of the current step of a finished tutorial.
const DONE := "done"
## A target starting so points at the tab of a screen: reaching it is what the step asked for.
const TAB_TARGET := "nav_"
## The file of E10-7: one chain of steps by number, and the hints read.
const OLD_SECTION := "tutorial"

var _path: String
var _rules: Tutorials
var _current := {}  # tutorial id -> current step id, or DONE; absent = never shown


func _init(path: String = DEFAULT_PATH, tutorials: Tutorials = null) -> void:
	_path = path
	_rules = tutorials if tutorials else Tutorials.load_from(DataLoader.new())
	var config := ConfigFile.new()
	if config.load(_path) != OK:
		return
	if config.has_section(OLD_SECTION):
		_read_old(config)
		return
	for id in _rules.ids():
		var saved := str(config.get_value(SECTION, id, ""))
		if saved == DONE or saved in _rules.chain(id):
			_current[id] = saved


func rules() -> Tutorials:
	return _rules


func is_done(tutorial_id: String = FIRST) -> bool:
	return _current.get(tutorial_id, "") == DONE


## Call at launch: a player who already won a fight and never saw a step needs no first session.
func begin(has_won: bool) -> void:
	if has_won and not _current.has(FIRST):
		skip(FIRST)


## The step to show now that `screen` is up and `facts` hold, "" for none. "" as a screen (a panel
## over the game) changes nothing.
func visit(screen: String, facts := PackedStringArray()) -> String:
	if screen == "":
		return ""
	_end_reached(screen)
	for id in _rules.ids():
		var step := _step_for(id, screen, facts)
		if step != "":
			return step
	return ""


## "Next" on a step: the one after it waits for its screen; after the last one the tutorial ends.
func next(step_id: String) -> void:
	var id := tutorial_of(step_id)
	if id == "" or is_done(id):
		return
	var following: String = _rules.step(step_id)["next"]
	_remember(id, following if following != "" else DONE)


## Ends a tutorial for good: completed or skipped.
func skip(tutorial_id: String) -> void:
	if tutorial_id in _rules.ids():
		_remember(tutorial_id, DONE)


## The tutorial starts again from its first step.
func replay(tutorial_id: String) -> void:
	if tutorial_id in _rules.ids():
		_remember(tutorial_id, tutorial_id)


## The tutorial a step belongs to, "" for none.
func tutorial_of(step_id: String) -> String:
	for id in _rules.ids():
		if step_id in _rules.chain(id):
			return id
	return ""


## Ends the tutorials whose last step sent the player to `screen`.
func _end_reached(screen: String) -> void:
	for id in _rules.ids():
		var step := _rules.step(_current.get(id, ""))
		if not step.is_empty() and step["next"] == "" and step["target"] == TAB_TARGET + screen:
			_remember(id, DONE)


func _step_for(id: String, screen: String, facts: PackedStringArray) -> String:
	if is_done(id):
		return ""
	var chain := _rules.chain(id)
	var at := maxi(chain.find(_current.get(id, "")), 0)
	for i in range(at, chain.size()):
		if _rules.matches(chain[i], screen, facts):
			_remember(id, chain[i])
			return chain[i]
		# The current step may be passed, a later one that only talks has to be seen first.
		if i > at and _rules.step(chain[i])["target"] == "":
			break
	for i in at + 1:
		if _rules.step(chain[i])["target"] == "":
			return ""
	for i in at:
		if _rules.matches(chain[i], screen, facts):
			return chain[i]
	return ""


func _read_old(config: ConfigFile) -> void:
	var chain := _rules.chain(FIRST)
	if bool(config.get_value(OLD_SECTION, "done", false)):
		_current[FIRST] = DONE
	else:
		var step := int(config.get_value(OLD_SECTION, "step", 0))
		if step > 0 and not chain.is_empty():
			_current[FIRST] = chain[mini(step, chain.size() - 1)]
	for hint: String in config.get_value(OLD_SECTION, "hints", []):
		if hint in _rules.ids():
			_current[hint] = DONE


func _remember(id: String, value: String) -> void:
	if _current.get(id, "") == value:
		return
	_current[id] = value
	var config := ConfigFile.new()
	for other: String in _current:
		config.set_value(SECTION, other, _current[other])
	if config.save(_path) != OK:
		push_warning("tutorial: cannot write %s" % _path)
