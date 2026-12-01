class_name Leveling
extends RefCounted
## Monster levels and Storyteller Rank (E4-2, GDD §6, decisions on #22): the Souls and gold needed per
## level, the weekly level cap, the cap set by the Storyteller Rank, and the Storyteller XP per
## rank. Every value is read from `balance.csv`; PlayerState applies them (`level_up`,
## `grant_win_souls`, `add_storyteller_xp`).
##
## The weekly cap takes the number of weeks since launch as an input: the week count (and later the
## cap itself) comes from the server config (#52), so the core never reads a clock here.

## balance.csv ids, by field.
const BALANCE_IDS := {
	"souls_base": "level_souls_base",
	"souls_growth": "level_souls_growth",
	"gold_base": "level_gold_base",
	"gold_growth": "level_gold_growth",
	"cap_start": "level_cap_start",
	"cap_weekly_step": "level_cap_weekly_step",
	"cap_rank_offset": "level_cap_rank_offset",
	"rank_xp_base": "storyteller_xp_base",
	"rank_xp_growth": "storyteller_xp_growth",
}

var souls_base := 0.0
var souls_growth := 0.0
var gold_base := 0.0
var gold_growth := 0.0
var cap_start := 0.0
var cap_weekly_step := 0.0
var cap_rank_offset := 0.0
var rank_xp_base := 0.0
var rank_xp_growth := 0.0
## From `economy.csv`: share taken off a level this far or further below the cap.
var discount := 0.0
var discount_gap := 0


## `balance` and `economy` are the DataLoader tables; without `economy` no level is cheaper. Missing
## values go to `loader.errors`.
func _init(loader: DataLoader, balance: Dictionary, economy := {}) -> void:
	if not economy.is_empty():
		discount = economy.get("catchup_cost_discount", {}).get("value", 0.0)
		discount_gap = int(economy.get("catchup_cost_discount_level_gap", {}).get("value", 0))
		if discount < 0.0 or discount >= 1.0 or discount_gap < 1:
			loader.errors.append("economy: invalid catch-up discount")
	for field: String in BALANCE_IDS:
		var id: String = BALANCE_IDS[field]
		if balance.has(id):
			set(field, float(balance[id]["value"]))
		else:
			loader.errors.append("balance: missing value \"%s\"" % id)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Leveling:
	return Leveling.new(loader, loader.load_table("balance", data_dir),
			loader.load_table("economy", data_dir))


## Souls a monster needs to go from `level` to `level + 1`: base × growth^level, less the catch-up
## discount under the level cap `cap` (0: none). 0 at the last level.
func souls_to_next(level: int, cap := 0) -> int:
	if level >= PlayerState.LEVEL_MAX:
		return 0
	return roundi(souls_base * pow(souls_growth, level) * _price(level, cap))


## Gold paid to go from `level` to `level + 1`, discounted like the Souls. 0 at the last level.
func gold_to_next(level: int, cap := 0) -> int:
	if level >= PlayerState.LEVEL_MAX:
		return 0
	return roundi(gold_base * pow(gold_growth, level) * _price(level, cap))


## Weekly level cap after `weeks_since_launch` full weeks: start + step × weeks, within 1..60.
func level_cap(weeks_since_launch: int) -> int:
	var cap := roundi(cap_start + cap_weekly_step * maxi(weeks_since_launch, 0))
	return clampi(cap, PlayerState.LEVEL_MIN, PlayerState.LEVEL_MAX)


## The cap to play with: the server's, or the launch one while it is unknown (0).
func effective_cap(server_cap: int) -> int:
	return clampi(server_cap, PlayerState.LEVEL_MIN, PlayerState.LEVEL_MAX) if server_cap > 0 \
			else level_cap(0)


## Level cap set by the Storyteller Rank: offset + rank, within 1..60.
func rank_level_cap(rank: int) -> int:
	return clampi(roundi(cap_rank_offset) + rank, PlayerState.LEVEL_MIN, PlayerState.LEVEL_MAX)


## Highest level a monster may reach: min(weekly cap, rank cap).
func max_level(weekly_cap: int, rank: int) -> int:
	return mini(weekly_cap, rank_level_cap(rank))


## Storyteller XP needed to go from `rank` to `rank + 1`: base × growth^rank (at least 1).
func rank_xp_to_next(rank: int) -> int:
	return maxi(1, roundi(rank_xp_base * pow(rank_xp_growth, rank)))


## Share of the full price of `level` under the cap `cap`.
func _price(level: int, cap: int) -> float:
	return 1.0 - discount if cap > 0 and discount_gap > 0 and cap - level >= discount_gap else 1.0
