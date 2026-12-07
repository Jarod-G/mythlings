class_name Tutorials
extends RefCounted
## The tutorials of the game (E12-1), one step per `tutorials.csv` row: the trigger that shows it
## ("<screen>" or "<screen>:<fact>"), the control it points at ("" for none), its line and the step
## after it. A tutorial is a chain of steps, named after its first one.

## What a trigger may wait for, besides its screen (see `facts`).
const FACTS: Array[String] = ["unlocked_quests", "unlocked_well", "unlocked_echo",
		"unlocked_titan", "first_fragment", "first_relic", "can_level", "chest_ready",
		"claimable_quest", "team_full"]

var _rows := {}  # step id -> row
var _chains := {}  # tutorial id -> PackedStringArray of step ids


## `table` is the DataLoader "tutorials" table. Invalid data goes to `loader.errors` and leaves no
## tutorial.
func _init(loader: DataLoader, table: Dictionary) -> void:
	var problems := PackedStringArray()
	var followers := {}
	for id: String in table:
		var row: Dictionary = table[id]
		var trigger: PackedStringArray = (row["trigger"] as String).split(":")
		if trigger[0] == "" or trigger.size() > 2 or (trigger.size() == 2
				and not trigger[1] in FACTS):
			problems.append("tutorials: invalid trigger of \"%s\"" % id)
		if row["next"] != "":
			if not table.has(row["next"]):
				problems.append("tutorials: unknown next step of \"%s\"" % id)
			followers[row["next"]] = true
	if problems.is_empty():
		var reached := 0
		for id: String in table:
			if followers.has(id):
				continue
			var steps := PackedStringArray()
			var following := id
			while following != "" and not steps.has(following):
				steps.append(following)
				following = table[following]["next"]
			if following != "":
				problems.append("tutorials: \"%s\" loops" % id)
			_chains[id] = steps
			reached += steps.size()
		if reached < table.size():
			problems.append("tutorials: a loop of steps never starts")
	if not problems.is_empty():
		loader.errors.append_array(problems)
		_chains.clear()
		return
	_rows = table.duplicate(true)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Tutorials:
	return Tutorials.new(loader, loader.load_table("tutorials", data_dir))


## The tutorials, in the order of the data.
func ids() -> PackedStringArray:
	return PackedStringArray(_chains.keys())


## The step ids of a tutorial, in order; empty for an unknown one.
func chain(tutorial_id: String) -> PackedStringArray:
	return _chains.get(tutorial_id, PackedStringArray()).duplicate()


## Copy of a step, {} if unknown: {id, trigger, target, text_key, next, forced}.
func step(step_id: String) -> Dictionary:
	return _rows.get(step_id, {}).duplicate()


## True for a step of the forced path (E12-10): everything but its target is blocked and no skip is
## offered, until the player does what it asks.
func is_forced(step_id: String) -> bool:
	return int(_rows.get(step_id, {}).get("forced", 0)) in [1, 2, 3]


## True for a forced step that ends when what it asks was done (`forced` 3): a touch is not enough, for
## a hold button that a short tap does not press (Niveau +1). The owner tells when it was done.
func ends_on_outcome(step_id: String) -> bool:
	return int(_rows.get(step_id, {}).get("forced", 0)) == 3


## True when the tutorial `tutorial_id` starts with a forced step.
func is_forced_tutorial(tutorial_id: String) -> bool:
	var steps := chain(tutorial_id)
	return not steps.is_empty() and is_forced(steps[0])


## The tutorials with a step that waits for `fact`.
func waiting_for(fact: String) -> PackedStringArray:
	var ids := PackedStringArray()
	for id in _chains:
		for step_id: String in _chains[id]:
			var trigger: PackedStringArray = (_rows[step_id]["trigger"] as String).split(":")
			if trigger.size() == 2 and trigger[1] == fact:
				ids.append(id)
				break
	return ids


## True for a forced step that also ends when its control is touched (`forced` 2, E12-10): the
## steps that point at a control that stays on screen (the Grimoire tab, the chest).
func advances_on_touch(step_id: String) -> bool:
	return int(_rows.get(step_id, {}).get("forced", 0)) == 2


## The screen a step shows on.
func screen_of(step_id: String) -> String:
	return (_rows[step_id]["trigger"] as String).get_slice(":", 0)


## True when `screen` is the one of the step and the fact it waits for, if any, holds.
func matches(step_id: String, screen: String, facts_held: PackedStringArray) -> bool:
	var trigger: PackedStringArray = (_rows[step_id]["trigger"] as String).split(":")
	return trigger[0] == screen and (trigger.size() == 1 or trigger[1] in facts_held)


## The FACTS that hold for `state`.
static func facts(state: PlayerState, unlocks: UnlockRules,
		chapters_done: int) -> PackedStringArray:
	var held := PackedStringArray()
	for mode: String in ["quests", "well", "echo", "titan"]:
		if unlocks.is_unlocked(mode, state.get_storyteller_rank(), chapters_done):
			held.append("unlocked_%s" % mode)
	if state.get_team().size() >= PlayerState.TEAM_SIZE_MAX:
		held.append("team_full")
	var owned := state.get_monster_ids()
	if Array(owned).any(func(id: String) -> bool: return state.get_fragments(id) > 0):
		held.append("first_fragment")
	if Array(owned).any(func(id: String) -> bool:
			return state.get_monster(id)["relics"].any(
					func(relic: Variant) -> bool: return relic != null)):
		held.append("first_relic")
	return held
