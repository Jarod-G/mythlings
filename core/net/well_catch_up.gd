class_name WellCatchUp
extends RefCounted
## Sends the best Well floor once when the server does not have it (cleared before scores were
## sent, or lost from the queue).


## Asks for the player's rank and submits `Well.best_floor_submission` when it is behind. Does
## nothing without an answer from the server: the next launch asks again.
static func run(well: Well, scores: ScoreService, state: PlayerState) -> void:
	var submission := well.best_floor_submission(state)
	if submission.is_empty():
		return
	var answer: Dictionary = await scores.fetch_my_rank(submission["mode"], submission["period"])
	if not answer["ok"] or answer["offline"]:
		return
	var row: Variant = answer["row"]
	if row == null or row.get("score", 0) < submission["score"]:
		await scores.submit(submission)
