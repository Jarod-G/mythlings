class_name Upgrades
extends RefCounted
## Awakening and forged relics (E4-4, GDD §6): their costs and the stats they give, with no
## randomness. Stars come from `awakening.csv`, relic stats from `relic_stats.csv`, relic gold costs
## from `balance.csv`. PlayerState applies them (`awaken`, `forge_relic`, `upgrade_relic`).
##
## Bonuses are shares of the stat at the monster's level: awakening raises HP, ATK and DEF; the two
## relics add up on their stat; awakening and relics multiply.

## Stats a relic can raise (C3 `relics[].stat`).
const RELIC_STATS: Array[String] = ["hp", "atk", "def", "spd"]
const AWAKENED_STATS: Array[String] = ["hp", "atk", "def"]

## balance.csv ids of the shard rate and the relic gold costs, by field.
const BALANCE_IDS := {
	"shard_fragments": "awakening_shard_fragments",
	"forge_base": "relic_forge_gold",
	"upgrade_base": "relic_upgrade_gold_base",
	"upgrade_growth": "relic_upgrade_gold_growth",
}

## Fragments one awakening shard replaces.
var shard_fragments := 1.0
var forge_base := 0.0
var upgrade_base := 0.0
var upgrade_growth := 0.0

var _stars := {}  # stars -> awakening row
var _relics := {}  # stat -> relic_stats row


## Takes the DataLoader tables "awakening", "relic_stats" and "balance". Missing values go to
## `loader.errors`.
func _init(loader: DataLoader, awakening: Dictionary, relic_stats: Dictionary, balance: Dictionary) -> void:
	for row: Dictionary in awakening.values():
		_stars[row["stars"]] = row
	for stars in range(1, PlayerState.STARS_MAX + 1):
		if not _stars.has(stars):
			loader.errors.append("awakening: missing row for %d stars" % stars)
	for stat in RELIC_STATS:
		if relic_stats.has(stat):
			_relics[stat] = relic_stats[stat]
		else:
			loader.errors.append("relic_stats: missing stat \"%s\"" % stat)
	for field: String in BALANCE_IDS:
		var id: String = BALANCE_IDS[field]
		if balance.has(id):
			set(field, float(balance[id]["value"]))
		else:
			loader.errors.append("balance: missing value \"%s\"" % id)


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Upgrades:
	return Upgrades.new(loader, loader.load_table("awakening", data_dir),
			loader.load_table("relic_stats", data_dir), loader.load_table("balance", data_dir))


## {fragments, essences} to go from `stars - 1` to `stars`.
func awakening_cost(stars: int) -> Dictionary:
	var row: Dictionary = _stars[stars]
	return {"fragments": row["fragments"], "essences": row["essences"]}


## The most fragments awakening shards may replace to reach `stars`.
func shard_cap(stars: int) -> int:
	return _stars[stars]["shard_fragments_max"]


## How the fragments to reach `stars` are paid with `held` of them: {fragments, shards, covered}.
## Held fragments go first, awakening shards replace the rest; `covered` is false when the rest is
## above the cap of the step. Whether the shards are owned is the player's state.
func fragment_payment(stars: int, held: int) -> Dictionary:
	var need: int = _stars[stars]["fragments"]
	var used := clampi(held, 0, need)
	return {"fragments": used, "shards": ceili((need - used) / shard_fragments),
			"covered": need - used <= shard_cap(stars)}


## Total share added to HP, ATK and DEF at `stars` (0 without a star).
func awakening_bonus(stars: int) -> float:
	return _stars[stars]["stat_bonus"] if _stars.has(stars) else 0.0


## Gold to forge a new relic (+0).
func forge_gold() -> int:
	return roundi(forge_base)


## Gold to raise a relic from `plus` to `plus + 1`: base × growth^plus.
func upgrade_gold(plus: int) -> int:
	return roundi(upgrade_base * pow(upgrade_growth, plus))


## Share a relic of `stat` at `plus` adds to that stat.
func relic_bonus(stat: String, plus: int) -> float:
	if not _relics.has(stat):
		return 0.0
	return _relics[stat]["base_bonus"] + _relics[stat]["bonus_per_plus"] * plus


## A copy of `definition` (already at its level) with the awakening and relic bonuses. `relics` is
## the C3 array: one `null` or {stat, plus} per slot.
func boosted(definition: MonsterDef, stars: int, relics: Array) -> MonsterDef:
	var stats := {}
	for stat in RELIC_STATS:
		var relic_share := 0.0
		for relic: Variant in relics:
			# A unique relic raises no stat: its effect is in the fight (UniqueRelics).
			if relic != null and relic.get("stat") == stat:
				relic_share += relic_bonus(stat, relic["plus"])
		var awakened := awakening_bonus(stars) if stat in AWAKENED_STATS else 0.0
		stats[stat] = roundi(definition.get(stat) * (1.0 + awakened) * (1.0 + relic_share))
	return definition.with_stats(stats)


## The fighting stats of an owned monster (`PlayerState.get_monster`): level, then awakening and
## relics. `level_growth` is balance.csv `stat_growth_per_level`.
func combat_definition(definition: MonsterDef, owned: Dictionary, level_growth: float) -> MonsterDef:
	return boosted(definition.at_level(owned["level"], level_growth), owned["stars"], owned["relics"])
