class_name ModeUnlocks
extends RefCounted
## Stand-in for the unlock rules of the game modes (GDD §2) until the core provides them from
## data/. The home screen and the navigation bar only ask these questions.

## In the order of the home cards.
const MODES: Array[String] = ["campaign", "expeditions", "quests", "echo", "titan", "well"]
## Storyteller Rank that opens a mode; a mode in neither table is open from the start.
const REQUIRED_RANK := {"quests": 3, "well": 5, "echo": 10}
## Campaign chapter to finish to open a mode.
const REQUIRED_CHAPTER := {"titan": 1}


static func required_rank(mode: String) -> int:
	return REQUIRED_RANK.get(mode, 0)


static func required_chapter(mode: String) -> int:
	return REQUIRED_CHAPTER.get(mode, 0)


static func is_unlocked(mode: String, rank: int, chapters_done: int) -> bool:
	return rank >= required_rank(mode) and chapters_done >= required_chapter(mode)
