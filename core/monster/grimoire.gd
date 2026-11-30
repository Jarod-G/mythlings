class_name Grimoire
extends RefCounted
## What the Grimoire knows about each monster (E10-5): how far the player knows it, collection
## completion, element matchups, where it can be captured and the hidden links found.

## Never met: only its page, without its name.
const UNKNOWN := "unknown"
## Met, not owned: a victory has moved its Thread of Fate.
const SEEN := "seen"
const OWNED := "owned"
const STATUSES: Array[String] = [OWNED, SEEN, UNKNOWN]

var _catalog: MonsterCatalog
var _campaign: Campaign
var _well: Well
var _links: HiddenLinks


func _init(catalog: MonsterCatalog, campaign: Campaign, well: Well, links: HiddenLinks) -> void:
	_catalog = catalog
	_campaign = campaign
	_well = well
	_links = links


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> Grimoire:
	return Grimoire.new(MonsterCatalog.load_from(loader, data_dir),
			Campaign.load_from(loader, data_dir), Well.load_from(loader, data_dir),
			HiddenLinks.load_from(loader, data_dir))


static func status(state: PlayerState, monster_id: String) -> String:
	if state.owns(monster_id):
		return OWNED
	return SEEN if state.get_thread_of_fate(monster_id) > 0 else UNKNOWN


## The elements `element` has the advantage against.
static func strong_against(element: String) -> PackedStringArray:
	return PackedStringArray(TypeChart.BEATS.get(element, []))


## The elements that have the advantage against `element`.
static func weak_against(element: String) -> PackedStringArray:
	return PackedStringArray(TypeChart.BEATS.keys().filter(
			func(other: String) -> bool: return element in TypeChart.BEATS[other]))


## Share of the monsters of `element` that are owned, in whole percent (rounded down).
func element_completion(state: PlayerState, element: String) -> int:
	return _percent(state, Array(_catalog.ids()).filter(
			func(id: String) -> bool: return _catalog.get_def(id).element == element))


## The campaign regions, in play order.
func regions() -> PackedStringArray:
	var result := PackedStringArray()
	for id in _campaign.level_ids():
		var region: String = _campaign.level(id)["region"]
		if not region in result:
			result.append(region)
	return result


## Share of the monsters captured in `region` that are owned, in whole percent (rounded down).
func region_completion(state: PlayerState, region: String) -> int:
	var ids := {}
	for level_id in _campaign.level_ids():
		var level := _campaign.level(level_id)
		if level["region"] == region:
			for id: String in level["captures"]:
				ids[id] = true
	return _percent(state, ids.keys())


## Where `monster_id` can be captured: {campaign: {region: [level numbers]}, well: [floors]}.
func sources(monster_id: String) -> Dictionary:
	var campaign := {}
	for level_id in _campaign.level_ids():
		var level := _campaign.level(level_id)
		if monster_id in level["captures"]:
			campaign.get_or_add(level["region"], []).append(level["number"])
	var floors := []
	for number in range(1, _well.floor_count() + 1):
		if _well.get_floor(number)["capture"] == monster_id:
			floors.append(number)
	return {"campaign": campaign, "well": floors}


## The earliest place to capture `monster_id`, the campaign before the Well: {region, number},
## region "" for a Well floor; {} when there is none.
func first_source(monster_id: String) -> Dictionary:
	var all := sources(monster_id)
	for region: String in all["campaign"]:
		return {"region": region, "number": all["campaign"][region][0]}
	if all["well"].is_empty():
		return {}
	return {"region": "", "number": all["well"][0]}


## The hidden links of `monster_id` the player has found, by owning both monsters:
## [{id, partner}].
func found_links(state: PlayerState, monster_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in _links.ids():
		var pair := _links.pair(id)
		var at := pair.find(monster_id)
		if at >= 0 and state.owns(pair[0]) and state.owns(pair[1]):
			result.append({"id": id, "partner": pair[1 - at]})
	return result


static func _percent(state: PlayerState, ids: Array) -> int:
	if ids.is_empty():
		return 0
	return floori(100.0 * ids.filter(state.owns).size() / ids.size())
