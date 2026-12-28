class_name RankWays
extends RefCounted
## What stands between a player and a Storyteller Rank (#937): the XP missing and up to two ways
## to earn some now, the most rewarding first: the day's quests, sweeps, the next campaign level.

const QUESTS := "quests"
const SWEEP := "sweep"
const LEVEL := "level"
const MAX_WAYS := 2

var _campaign: Campaign
var _dailies: Dailies
var _leveling: Leveling
var _unlocks: UnlockRules


func _init(campaign: Campaign, dailies: Dailies, leveling: Leveling, unlocks: UnlockRules) -> void:
	_campaign = campaign
	_dailies = dailies
	_leveling = leveling
	_unlocks = unlocks


## {rank, needed, xp, xp_next, missing, ways: [{kind, xp, level_id}]} on the game day `day`.
## `level_id` is "" for the quests. A rank already reached misses nothing and has no way.
func of(state: PlayerState, needed: int, day: String) -> Dictionary:
	var rank := state.get_storyteller_rank()
	var xp := state.get_storyteller_xp()
	var missing := 0
	for step in range(rank, needed):
		missing += _leveling.rank_xp_to_next(step)
	var ways: Array[Dictionary] = []
	if rank < needed:
		missing -= xp
		for way in [_quests(state, day), _sweep(state, day), _level(state)]:
			if not way.is_empty():
				# Kept in this order among equals.
				var at := 0
				while at < ways.size() and ways[at]["xp"] >= way["xp"]:
					at += 1
				ways.insert(at, way)
	return {"rank": rank, "needed": needed, "xp": xp, "xp_next": _leveling.rank_xp_to_next(rank),
			"missing": missing, "ways": ways.slice(0, MAX_WAYS)}


func _quests(state: PlayerState, day: String) -> Dictionary:
	var dailies := state.get_dailies()
	if dailies["day"] != day or not _unlocks.is_unlocked("quests", state.get_storyteller_rank(),
			_campaign.chapters_done(state)):
		return {}
	var total := 0
	for entry: Dictionary in dailies["quests"]:
		if not entry["claimed"]:
			total += int(_dailies.quest(entry["id"]).get("xp", 0))
	return {"kind": QUESTS, "xp": total, "level_id": ""} if total > 0 else {}


## The sweeps left today on the 3 star level that gives the most.
func _sweep(state: PlayerState, day: String) -> Dictionary:
	var left := _campaign.sweeps_left(state, day)
	var best := ""
	for id: String in _campaign.level_ids():
		if state.get_level_stars(id) >= Campaign.STARS_MAX \
				and (best == "" or _campaign.level(id)["souls"] > _campaign.level(best)["souls"]):
			best = id
	if best == "" or left <= 0:
		return {}
	return {"kind": SWEEP, "xp": _souls(state, best) * left, "level_id": best}


func _level(state: PlayerState) -> Dictionary:
	var id := _campaign.current_level(state)
	if id == "" or state.get_level_stars(id) > 0:
		return {}
	return {"kind": LEVEL, "xp": _souls(state, id), "level_id": id}


func _souls(state: PlayerState, level_id: String) -> int:
	return roundi(_campaign.level(level_id)["souls"] * _campaign.wind(state))
