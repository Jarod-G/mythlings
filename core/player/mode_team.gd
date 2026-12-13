class_name ModeTeam
extends RefCounted
## Which team a mode with its own saved team (C3 v12 `mode_teams`: Titan, daily Echo) opens with,
## and what it remembers (#651).


## The units saved for `mode`, the main team while none is.
static func roster(state: PlayerState, mode: String) -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	var saved := state.get_mode_team(mode)
	units.assign(saved if not saved.is_empty() else state.get_team())
	return units


## Saves the team that fights in `mode`. While the saved one holds an `exhausted` monster (E6-8), the
## swap is for this time only: that monster is still there when it is rested.
static func remember(state: PlayerState, mode: String, team: Array, exhausted: PackedStringArray,
		now: int) -> void:
	if state.get_mode_team(mode).any(func(unit: Dictionary) -> bool:
			return unit["monster_id"] in exhausted):
		return
	state.set_mode_team(mode, team, now)
