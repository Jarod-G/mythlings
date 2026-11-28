class_name Leveling
extends RefCounted
## Monster levels and Storyteller Rank (E4-2, GDD §6): the XP and gold needed per level, the
## weekly level cap, and the Storyteller XP per rank. Every value is read from `economy.csv`;
## PlayerState applies them (`level_up`, `add_storyteller_xp`).
##
## The cap takes the number of weeks since launch as an input: the week count (and later the cap
## itself) comes from the server config (#52), so the core never reads a clock here.

## economy.csv ids, by field.
const ECONOMY_IDS := {
	"xp_base": "level_xp_base",
	"xp_growth": "level_xp_growth",
	"gold_base": "level_gold_base",
	"gold_growth": "level_gold_growth",
	"cap_start": "level_cap_start",
	"cap_weekly_step": "level_cap_weekly_step",
	"rank_xp_base": "storyteller_xp_base",
	"rank_xp_growth": "storyteller_xp_growth",
}

var xp_base := 0.0
var xp_growth := 0.0
var gold_base := 0.0
var gold_growth := 0.0
var cap_start := 0.0
var cap_weekly_step := 0.0
var rank_xp_base := 0.0
var rank_xp_growth := 0.0


## `economy` is the DataLoader "economy" table. Missing values go to `loader.errors`.
func _init(loader: DataLoader, economy: Dictionary) -> void:
	for field: String in ECONOMY_IDS:
		var id: String = ECONOMY_IDS[field]
		if economy.has(id):
			set(field, float(economy[id]["value"]))
		else:
			loader.errors.append("economy: missing value \"%s\"" % id)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Leveling:
	return Leveling.new(loader, loader.load_table("economy", data_dir))


## XP a monster needs to go from `level` to `level + 1`: base × growth^level. 0 at the last level.
func xp_to_next(level: int) -> int:
	if level >= PlayerState.LEVEL_MAX:
		return 0
	return roundi(xp_base * pow(xp_growth, level))


## Gold paid to go from `level` to `level + 1`: base × growth^level. 0 at the last level.
func gold_to_next(level: int) -> int:
	if level >= PlayerState.LEVEL_MAX:
		return 0
	return roundi(gold_base * pow(gold_growth, level))


## Level cap after `weeks_since_launch` full weeks: start + step × weeks, within 1..60.
func level_cap(weeks_since_launch: int) -> int:
	var cap := roundi(cap_start + cap_weekly_step * maxi(weeks_since_launch, 0))
	return clampi(cap, PlayerState.LEVEL_MIN, PlayerState.LEVEL_MAX)


## Storyteller XP needed to go from `rank` to `rank + 1`: base × growth^rank (at least 1).
func rank_xp_to_next(rank: int) -> int:
	return maxi(1, roundi(rank_xp_base * pow(rank_xp_growth, rank)))
