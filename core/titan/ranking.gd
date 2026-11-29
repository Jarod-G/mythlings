class_name Ranking
extends RefCounted
## The order of two leaderboard rows (contract C4 §2). The server ranks; this is the same rule for
## the core and its tests.


## True when row `a` ranks before `b`: higher score, then lower team power, then fewer attempts,
## then the earlier submission. Rows hold "score", "team_power", "attempts" and "created_at".
static func ranks_before(a: Dictionary, b: Dictionary) -> bool:
	if a["score"] != b["score"]:
		return a["score"] > b["score"]
	for key: String in ["team_power", "attempts"]:
		if a[key] != b[key]:
			return a[key] < b[key]
	return a["created_at"] < b["created_at"]
