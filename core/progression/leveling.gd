class_name Leveling
extends RefCounted
## Monster levels and Storyteller Rank (E4-2, GDD §6, decisions on #22): the Souls and gold needed per
## level, the level cap (weekly, raised by the region Titans beaten, #890), the cap set by the Storyteller Rank, and the Storyteller XP per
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
	"cap_titan_step": "level_cap_titan_step",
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
var cap_titan_step := 0.0
## The campaign level of each region Titan (its last one), in campaign order.
var titans := PackedStringArray()
var _titan_regions := {}  # level id -> region id
## The number of the level where a region Titan stands.
const TITAN_LEVEL := 20
var rank_xp_base := 0.0
var rank_xp_growth := 0.0
## From `economy.csv`: share taken off a level this far or further below the cap.
var discount := 0.0
var discount_gap := 0


## `balance`, `economy` and `levels` (campaign_levels) are the DataLoader tables; without `economy` no
## level is cheaper, without `levels` no Titan raises the cap. Missing values go to `loader.errors`.
func _init(loader: DataLoader, balance: Dictionary, economy := {}, levels := {}) -> void:
	for id: String in levels:
		if levels[id]["number"] == TITAN_LEVEL:
			titans.append(id)
			_titan_regions[id] = levels[id]["region"]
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
	var levels := {}
	if FileAccess.file_exists(data_dir.path_join("campaign_levels.csv")):
		levels = loader.load_table("campaign_levels", data_dir)
	return Leveling.new(loader, loader.load_table("balance", data_dir),
			loader.load_table("economy", data_dir), levels)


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


## The region Titans `state` has beaten in the campaign.
func titans_beaten(state: PlayerState) -> int:
	return Array(titans).filter(
			func(id: String) -> bool: return state.get_level_stars(id) > 0).size()


## The cap that `beaten` region Titans give on their own.
func titan_cap(beaten: int) -> int:
	return clampi(roundi(cap_start + cap_titan_step * beaten), PlayerState.LEVEL_MIN,
			PlayerState.LEVEL_MAX)


## The cap of `state` (#890), before the one of its Rank: the higher of the server's (`server_cap`,
## 0 while unknown) and the one of the Titans beaten. Giving it its own result back changes nothing.
func cap_for(state: PlayerState, server_cap: int) -> int:
	var beaten := titans_beaten(state)
	var cap := effective_cap(server_cap)
	return maxi(cap, titan_cap(beaten)) if beaten > 0 else cap


## Whether beating one more region Titan would raise the cap of `state`.
func titan_would_raise(state: PlayerState, server_cap: int) -> bool:
	return titan_cap(titans_beaten(state) + 1) > cap_for(state, server_cap)


## The level of the Titan whose first defeat would raise the cap, "" when none would.
func raising_titan(state: PlayerState, server_cap: int) -> String:
	if not titan_would_raise(state, server_cap):
		return ""
	for id in titans:
		if state.get_level_stars(id) == 0:
			return id
	return ""


## The region of a Titan level, "" for another.
func titan_region(level_id: String) -> String:
	return _titan_regions.get(level_id, "")


## The Rank that lets a monster reach `level`.
func rank_for_level(level: int) -> int:
	return maxi(level - roundi(cap_rank_offset), 1)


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
