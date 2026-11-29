class_name TitanRanks
extends RefCounted
## Claims the rank reward of finished Titan weeks (E6-11): asks the server for the final rank and
## hands it to `Titan.claim_rank`, with the ranked team a top 100 rank needs.

## A claim ended.
signal finished

## After a week ends, late scores are still accepted (server `submit_grace_minutes`): a rank read
## before that delay may still move.
const CLOSE_MARGIN_SECONDS := 600
const WEEK_SECONDS := 7 * 86400

var _titan: Titan
var _scores: ScoreService
var _busy := false


func _init(titan: Titan, scores: ScoreService) -> void:
	_titan = titan
	_scores = scores


## Pays what can be: [{week, balanced, rank, total, scales, mist_shards}]. Weeks without a final
## answer are tried again at the next call. A call made while another is running waits for it and
## pays nothing.
func claim(state: PlayerState, now: int) -> Array[Dictionary]:
	var paid: Array[Dictionary] = []
	if _busy:
		await finished
		return paid
	_busy = true
	for balanced: bool in [false, true]:
		var mode := Titan.BALANCED_SCORE_MODE if balanced else Titan.SCORE_MODE
		for week in weeks_to_claim(state, now, balanced):
			var answer: Dictionary = await _scores.fetch_my_rank(mode, week)
			if not answer["ok"] or answer["row"] == null \
					or not _is_final(week, answer["cached_at"]):
				continue
			var entry := _pay(state, week, answer["row"], now, balanced)
			if not entry.is_empty():
				paid.append(entry)
	_busy = false
	finished.emit()
	return paid


## The finished weeks that may still have a reward, oldest first: the last one played, as kept by
## the state, and last week, which a new attempt would have replaced there.
static func weeks_to_claim(state: PlayerState, now: int, balanced := false) -> Array[String]:
	var titan := state.get_titan(balanced)
	var weeks: Array[String] = []
	if titan["week"] == "":
		return weeks
	var current := Titan.week_of(GameDay.of(now))
	for week: String in [titan["week"], Titan.week_of(GameDay.of(now - WEEK_SECONDS))]:
		if week < current and week > titan["ranked_week"] and not week in weeks:
			weeks.append(week)
	weeks.sort()
	return weeks


static func _is_final(week: String, read_at: int) -> bool:
	return Titan.week_of(GameDay.of(read_at - CLOSE_MARGIN_SECONDS)) > week


## {} when this rank has no reward or the claim is refused.
func _pay(state: PlayerState, week: String, row: Dictionary, now: int,
		balanced: bool) -> Dictionary:
	var rank: int = row.get("rank", 0)
	var total: int = row.get("total", 0)
	if _titan.rank_reward(rank, total).is_empty():
		return {}
	var scales := state.get_currency("scales")
	var shards := state.get_currency("mist_shards")
	var team: Variant = row.get("team")
	var errors := _titan.claim_rank(state, week, rank, total, now, balanced,
			_whole(team) if team is Array else [])
	if not errors.is_empty():
		push_warning("titan rank: %s" % "; ".join(errors))
		return {}
	return {"week": week, "balanced": balanced, "rank": rank, "total": total,
			"scales": state.get_currency("scales") - scales,
			"mist_shards": state.get_currency("mist_shards") - shards}


## JSON numbers come back as floats; C1 units hold integers.
static func _whole(value: Variant) -> Variant:
	if value is float and value == floorf(value):
		return int(value)
	if value is Array:
		return value.map(_whole)
	if value is Dictionary:
		var copy := {}
		for key: Variant in value:
			copy[key] = _whole(value[key])
		return copy
	return value
