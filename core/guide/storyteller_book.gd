class_name StorytellerBook
extends RefCounted
## The pages of the Storyteller's Book (E10-9): chapters explaining the game, one idea per page.
## A page is {key, args (numbers read from the data, for the text of `key`)}, {term} (a glossary
## entry), {link} (a hidden link the player found), {skill} (a kind of skill) or {locked_mode} (the
## only page of a mode not
## open yet).

const CHAPTERS: Array[String] = ["goal", "fight", "skills", "placement", "elements", "roles", "lineages",
		"progression", "campaign", "well", "echo", "titan", "events", "expeditions", "quests", "currencies",
		"market", "captures"]
## Chapters about a mode of `mode_unlocks`, of the same id.
const MODE_CHAPTERS: Array[String] = ["campaign", "well", "echo", "titan", "expeditions", "quests"]
const SKILL_KINDS: Array[String] = ["passive", "ultimate", "attack"]
const ELEMENT_TERMS: Array[String] = ["flame", "tide", "sylve", "rock", "storm", "frost"]
const ROLE_TERMS: Array[String] = ["guardian", "blade", "arcanist", "support", "binder", "stalker"]
const LINEAGE_TERMS: Array[String] = ["totem_beast", "colossus", "wandering_spirit", "sylph",
		"drac", "hollow"]
const CURRENCY_TERMS: Array[String] = ["gold", "essences", "fragments", "scales", "mist_shards",
		"awakening_shards", "souls", "cloth", "mist_thread"]

var _balance: Dictionary
var _economy: Dictionary
var _unlocks: UnlockRules
var _capture: CaptureRules
var _upgrades: Upgrades
var _talents: Talents
var _campaign: Campaign
var _well: Well
var _grimoire: Grimoire
var _catalog: MonsterCatalog


static func load_from(loader: DataLoader, data_dir: String = DataLoader.DATA_DIR) -> StorytellerBook:
	var book := StorytellerBook.new()
	book._balance = loader.load_table("balance", data_dir)
	book._economy = loader.load_table("economy", data_dir)
	book._unlocks = UnlockRules.load_from(loader, data_dir)
	book._capture = CaptureRules.load_from(loader, data_dir)
	book._upgrades = Upgrades.load_from(loader, data_dir)
	book._talents = Talents.load_from(loader, data_dir)
	book._campaign = Campaign.load_from(loader, data_dir)
	book._well = Well.load_from(loader, data_dir)
	book._catalog = MonsterCatalog.load_from(loader, data_dir)
	book._grimoire = Grimoire.new(book._catalog, book._campaign, book._well,
			HiddenLinks.load_from(loader, data_dir))
	return book


func unlock_rules() -> UnlockRules:
	return _unlocks


func is_locked(chapter: String, state: PlayerState) -> bool:
	return chapter in MODE_CHAPTERS and not _unlocks.is_unlocked(chapter,
			state.get_storyteller_rank(), _campaign.chapters_done(state))


## The pages of a chapter for `state`, [] for an unknown one.
func pages(chapter: String, state: PlayerState) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if is_locked(chapter, state):
		result.append({"locked_mode": chapter})
		return result
	match chapter:
		"goal":
			result.append_array([_page(chapter, "story"), _page(chapter, "collect"),
					_page(chapter, "grow")])
		"fight":
			result.append_array([_page(chapter, "auto"),
					_page(chapter, "energy", [_value("energy_per_basic_attack"),
					_value("energy_per_hit_taken"), _value("energy_max")]),
					_page(chapter, "ultimate"), _page(chapter, "orders"),
					_page(chapter, "time", [_value("combat_time_limit")])])
		"skills":
			for kind in SKILL_KINDS:
				result.append({"skill": kind})
		"placement":
			result.append_array([_page(chapter, "grid", [PlayerState.TEAM_SIZE_MAX,
					PlayerState.GRID_ROWS, PlayerState.GRID_COLS]), _page(chapter, "rows"),
					_page(chapter, "back"),
					_page(chapter, "teams", [PlayerState.SAVED_TEAM_SLOTS])])
		"elements":
			result.append(_page(chapter, "intro", [
					_percent(_value_f("type_advantage_multiplier") - 1.0),
					_percent(1.0 - _value_f("type_disadvantage_multiplier"))]))
			result.append_array(_terms(ELEMENT_TERMS))
			result.append(_page(chapter, "light_mist"))
		"roles":
			result.append(_page(chapter, "intro"))
			result.append_array(_terms(ROLE_TERMS))
		"lineages":
			result.append(_page(chapter, "intro"))
			result.append_array(_terms(LINEAGE_TERMS + (["hidden_links"] as Array[String])))
			for link in _found_links(state):
				result.append({"link": link})
		"progression":
			result.append_array([
					_page(chapter, "level", [_percent(_value_f("stat_growth_per_level"))]),
					_page(chapter, "cap", [_value("level_cap_start"),
					_value("level_cap_weekly_step"), _value("level_cap_titan_step"),
					_value("level_cap_rank_offset")]),
					_page(chapter, "stars", [PlayerState.STARS_MAX,
					_percent(_upgrades.awakening_bonus(PlayerState.STARS_MAX))]),
					_page(chapter, "relics", [PlayerState.RELIC_SLOTS, _upgrades.forge_gold()]),
					_page(chapter, "talents", range(1, PlayerState.TALENT_TIERS + 1).map(
							func(tier: int) -> int: return _talents.tier_cost(tier)["min_level"])),
					_page(chapter, "gear")])
		"campaign":
			var first: String = _campaign.level_ids()[0]
			result.append_array([_page(chapter, "levels", [_campaign.region_level_ids(
					_campaign.level(first)["region"]).size()]),
					_page(chapter, "stars", [_value("campaign_two_star_max_ko")]),
					_page(chapter, "sweep", [_amount("campaign_sweep_daily_limit")])])
		"well":
			result.append_array([_page(chapter, "floors", [_well.floor_count()]),
					_page(chapter, "guardians", [Well.GUARDIAN_EVERY])])
		"echo":
			result.append_array([_page(chapter, "boss"),
					_page(chapter, "attempts", [_amount("echo_daily_attempts")])])
		"titan":
			result.append_array([_page(chapter, "boss"), _page(chapter, "attempts",
					[_amount("titan_daily_attempts"), _amount("titan_attempt_stock_max")]),
					_page(chapter, "rewards")])
		"events":
			result.append_array([_page(chapter, "cards"), _page(chapter, "reset"),
					_page(chapter, "hunt", [_amount(RareHunt.MULTIPLIER_ID)])])
		"expeditions":
			result.append_array([_page(chapter, "bench"), _page(chapter, "gains",
					[_amount("expedition_souls_per_monster_hour"),
					_amount("expedition_gold_per_monster_hour"),
					_amount("expedition_essence_hours_per_unit")]),
					_page(chapter, "limit", [_amount("expedition_max_hours")])])
		"quests":
			result.append_array([_page(chapter, "daily", [_amount("daily_quest_count")]),
					_page(chapter, "chest", [_amount("quest_chest_scales"),
					_amount("quest_chest_awakening_shards"), _amount("quest_chest_cloth")])])
		"currencies":
			result.append_array(_terms(CURRENCY_TERMS))
		"market":
			result.append(_page(chapter, "shops"))
		"captures":
			result.append_array([_page(chapter, "win"), _page(chapter, "thread",
					MonsterDef.RARITIES.map(func(rarity: String) -> int:
						return _capture.guaranteed_at(rarity))),
					_page(chapter, "guardians"), _page(chapter, "rare")])
	return result


## The ids of the hidden links found, each once.
func _found_links(state: PlayerState) -> Array[String]:
	var found: Array[String] = []
	for id in _catalog.ids():
		for link in _grimoire.found_links(state, id):
			if not link["id"] in found:
				found.append(link["id"])
	return found


func _value_f(id: String) -> float:
	return _balance[id]["value"]


func _value(id: String) -> int:
	return int(_balance[id]["value"])


## A value of `economy.csv`.
func _amount(id: String) -> int:
	return int(_economy[id]["value"])


static func _page(chapter: String, name: String, args: Array = []) -> Dictionary:
	return {"key": "book.%s.%s" % [chapter, name], "args": args}


static func _terms(terms: Array[String]) -> Array:
	return terms.map(func(term: String) -> Dictionary: return {"term": term})


static func _percent(share: float) -> int:
	return roundi(share * 100.0)
