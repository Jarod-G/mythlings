class_name RegionChests
extends RefCounted
## E10 #806: the star chests of each region, from `region_chests.csv`. A chest is ready when the
## stars won in its region reach its threshold, so stars won before count; it is opened by hand,
## once.

var _campaign: Campaign
var _rows := {}  # region -> stars -> row


## `table` is the DataLoader "region_chests" table. Invalid rows go to `loader.errors`.
func _init(loader: DataLoader, campaign: Campaign, table: Dictionary) -> void:
	_campaign = campaign
	for id: String in table:
		var row: Dictionary = table[id]
		if not row["region"] in campaign.regions() or row["stars"] < 1 \
				or row["stars"] > campaign.region_level_ids(row["region"]).size() * Campaign.STARS_MAX \
				or row["scales"] < 0 or row["awakening_shards"] < 0 or row["cloth"] < 0:
			loader.errors.append("region_chests: %s: unknown region, bad stars or negative reward" % id)
		else:
			_rows.get_or_add(row["region"], {})[row["stars"]] = row


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> RegionChests:
	return RegionChests.new(loader, Campaign.load_from(loader, data_dir),
			loader.load_table("region_chests", data_dir))


## The star thresholds of the chests of `region`, rising.
func thresholds(region: String) -> Array:
	var result: Array = _rows.get(region, {}).keys()
	result.sort()
	return result


## {stars, scales, awakening_shards, cloth, ...} of a chest, {} when there is none.
func reward(region: String, stars: int) -> Dictionary:
	return _rows.get(region, {}).get(stars, {}).duplicate()


## The stars won in `region`.
func stars_of(state: PlayerState, region: String) -> int:
	var total := 0
	for id in _campaign.region_level_ids(region):
		total += state.get_level_stars(id)
	return total


static func is_opened(state: PlayerState, region: String, stars: int) -> bool:
	return state.get_region_chests().get(region, []).any(
			func(step: Variant) -> bool: return int(step) == stars)


func is_ready(state: PlayerState, region: String, stars: int) -> bool:
	return not reward(region, stars).is_empty() and not is_opened(state, region, stars) \
			and stars_of(state, region) >= stars


## True when a chest of any region waits to be opened.
func has_ready(state: PlayerState) -> bool:
	return Array(_campaign.regions()).any(func(region: String) -> bool:
		return has_ready_in(state, region))


## True when a chest of `region` waits to be opened.
func has_ready_in(state: PlayerState, region: String) -> bool:
	return thresholds(region).any(func(stars: int) -> bool:
		return is_ready(state, region, stars))


## Pays a ready chest. Returns its reward, {} with no change otherwise.
func open(state: PlayerState, region: String, stars: int, now: int) -> Dictionary:
	if not is_ready(state, region, stars):
		return {}
	var row := reward(region, stars)
	if not state.open_region_chest(region, stars, row["scales"], row["awakening_shards"],
			row["cloth"], now):
		return {}
	return row
