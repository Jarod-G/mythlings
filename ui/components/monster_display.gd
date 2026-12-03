class_name MonsterDisplay
extends RefCounted
## How big a monster is drawn (E10-55): small sprites are scaled up a little so that all of them read
## well in a fight, a portrait or the Grimoire. Display only, no sprite file changes; a monster not
## listed is drawn at 1. The scale follows the visible height of the idle strip (target 34 px, steps
## of 0.25, at most 1.5 and 44 px wide).

const SCALES := {
	"ember_fox": 1.25,
	"granite_ram": 1.25,
	"scarab_ward": 1.25,
	"sun_cobra": 1.25,
	"tanuki_drummer": 1.25,
	"dvergr_smith": 1.25,
	"draugr_warrior": 1.25,
	"likho_one_eye": 1.25,
	"stribog_gust": 1.25,
	"tupilaq": 1.25,
	"pond_kappa": 1.25,
	"karasu_tengu": 1.25,
	"stone_komainu": 1.25,
}


static func scale_of(monster_id: String) -> float:
	return SCALES.get(monster_id, 1.0)
