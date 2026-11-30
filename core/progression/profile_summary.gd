class_name ProfileSummary
extends RefCounted
## What the Storyteller profile shows (E10-18): the collection, Well and campaign progress, and the
## team snapshot, taken again once it is `balance.csv` `profile_snapshot_hours` old.

const HOURS_ID := "profile_snapshot_hours"
const HOUR_SECONDS := 3600

var _catalog: MonsterCatalog
var _campaign: Campaign
var _power: TeamPower
var _period := 0


## A missing period goes to `loader.errors`.
func _init(loader: DataLoader, catalog: MonsterCatalog, campaign: Campaign, power: TeamPower,
		balance: Dictionary) -> void:
	_catalog = catalog
	_campaign = campaign
	_power = power
	if not balance.has(HOURS_ID):
		loader.errors.append("balance: missing value \"%s\"" % HOURS_ID)
	_period = int(balance.get(HOURS_ID, {}).get("value", 0)) * HOUR_SECONDS


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> ProfileSummary:
	var tables := {}
	for table: String in CombatEngine.TABLES:
		tables[table] = loader.load_table(table, data_dir)
	return ProfileSummary.new(loader, MonsterCatalog.load_from(loader, data_dir),
			Campaign.load_from(loader, data_dir), TeamPower.new(loader, tables), tables["balance"])


## Takes the snapshot of the saved team when it is due: the first time, then once per period. An
## empty team keeps the last one. True when it was taken.
func refresh(state: PlayerState, now: int) -> bool:
	var team := state.get_team()
	var taken_at: int = state.get_profile_snapshot()["taken_at"]
	if team.is_empty() or (taken_at > 0 and now - taken_at < _period):
		return false
	var ids := PackedStringArray(team.map(
			func(unit: Dictionary) -> String: return unit["monster_id"]))
	return state.record_profile_snapshot(ids, _power.of(state, team), now)


## {owned, total (monsters), well_floor, stars, max_stars (campaign)}.
func progress(state: PlayerState) -> Dictionary:
	var stars := 0
	for won: int in state.get_campaign_stars().values():
		stars += won
	return {"owned": Array(state.get_monster_ids()).filter(_catalog.has).size(),
			"total": _catalog.ids().size(), "well_floor": state.get_well_floor(), "stars": stars,
			"max_stars": _campaign.level_ids().size() * PlayerState.LEVEL_STARS_MAX}
