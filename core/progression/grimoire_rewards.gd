class_name GrimoireRewards
extends RefCounted
## E10 #739: what a region's Grimoire completion pays, from `grimoire_rewards.csv`: each step of
## each region is claimed by hand, once. The completion rule is `Grimoire.region_completion`; the
## title of a finished region comes from `Titles` once its last step is claimed.

const STEPS: Array[int] = [25, 50, 75, 100]

var _grimoire: Grimoire
var _rows := {}  # region -> percent -> row


## `table` is the DataLoader "grimoire_rewards" table. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, grimoire: Grimoire, table: Dictionary) -> void:
	_grimoire = grimoire
	for id: String in table:
		var row: Dictionary = table[id]
		if not row["region"] in grimoire.regions() or not row["percent"] in STEPS \
				or row["scales"] < 0 or row["awakening_shards"] < 0:
			loader.errors.append("grimoire_rewards: %s: unknown region or step, or negative reward" % id)
		else:
			_rows.get_or_add(row["region"], {})[row["percent"]] = row


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> GrimoireRewards:
	return GrimoireRewards.new(loader, Grimoire.load_from(loader, data_dir),
			loader.load_table("grimoire_rewards", data_dir))


func regions() -> PackedStringArray:
	return _grimoire.regions()


func completion(state: PlayerState, region: String) -> int:
	return _grimoire.region_completion(state, region)


## {scales, awakening_shards, ...} of a step, {} when there is none.
func reward(region: String, percent: int) -> Dictionary:
	return _rows.get(region, {}).get(percent, {}).duplicate()


static func is_claimed(state: PlayerState, region: String, percent: int) -> bool:
	return state.get_grimoire_rewards().get(region, []).any(
			func(step: Variant) -> bool: return int(step) == percent)


func is_ready(state: PlayerState, region: String, percent: int) -> bool:
	return not reward(region, percent).is_empty() and not is_claimed(state, region, percent) \
			and completion(state, region) >= percent


## True when a step of one of `among` (every region by default) waits to be claimed.
func has_ready(state: PlayerState, among: PackedStringArray = regions()) -> bool:
	return Array(among).any(func(region: String) -> bool:
		return STEPS.any(func(percent: int) -> bool: return is_ready(state, region, percent)))


## Pays a step that is ready. False, with no change, otherwise.
func claim(state: PlayerState, region: String, percent: int, now: int) -> bool:
	if not is_ready(state, region, percent):
		return false
	var row := reward(region, percent)
	return state.claim_grimoire_reward(region, percent, row["scales"], row["awakening_shards"], now)
