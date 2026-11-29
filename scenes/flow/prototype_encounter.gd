class_name PrototypeEncounter
extends RefCounted
## Stand-in data for the M1 flow (E7-1) until encounters come from data/ (campaign, E5-1): a fixed
## team of five prototype monsters against a fixed enemy team, with a fixed seed so that only the
## player's placement and orders change the outcome.

const ROSTER: Array[String] = ["ember_fox", "tide_sprite", "granite_ram", "lantern_wisp", "storm_hare"]
const LEVEL := 1
const SEED := 20261129
## [monster_id, row, col]
const ENEMIES := [
	["scarab_ward", 0, 1], ["draugr_warrior", 0, 0], ["sun_cobra", 1, 0],
	["kodama_sprout", 1, 1], ["amarok_wolf", 0, 2],
]


## The player's monsters, as PlacementScreen takes them: C1 units without a cell.
static func roster() -> Array[Dictionary]:
	var units: Array[Dictionary] = []
	for id in ROSTER:
		units.append({"monster_id": id, "level": LEVEL})
	return units


## The C1 combat input of `team` (the `teams.player` units) against the enemy team.
static func combat_input(team: Array[Dictionary]) -> Dictionary:
	var enemies := []
	for enemy: Array in ENEMIES:
		enemies.append({"monster_id": enemy[0], "level": LEVEL, "row": enemy[1], "col": enemy[2]})
	return {"version": 1, "mode": "tower", "seed": SEED,
			"teams": {"player": team.duplicate(true), "enemy": enemies}}
