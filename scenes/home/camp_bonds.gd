class_name CampBonds
extends RefCounted
## What the hearts of a team monster change at the camp (#862): made of place, movement and small
## effects on the sprite it already has. Heart 1 comes closer to the fire, heart 2 waves when the
## camp opens, heart 4 comes to sit near the player, heart 5 takes the pose of its lineage.
## Display only.

const SLEEP := "sleep"
const DANCE := "dance"
const SIT := "sit"
const MOON := "moon"
const POSES := {"totem_beast": SLEEP, "drac": SLEEP, "sylph": DANCE, "colossus": SIT,
		"wandering_spirit": MOON, "hollow": MOON}

const TO_FIRE := 10.0
const TO_FIRE_NEAR := 16.0
const NEAR_DROP := 6.0


static func pose(bond: Dictionary) -> String:
	return POSES.get(bond.get("lineage", ""), "") if bond.get("hearts", 0) >= 5 else ""


static func waves(bond: Dictionary) -> bool:
	return bond.get("hearts", 0) >= 2 and pose(bond) == ""


## How far from its usual spot it stands, `toward` being the direction of the fire.
static func offset(bond: Dictionary, toward: Vector2) -> Vector2:
	var hearts: int = bond.get("hearts", 0)
	if hearts >= 4:
		return toward * TO_FIRE_NEAR + Vector2(0, NEAR_DROP)
	return toward * TO_FIRE if hearts >= 1 else Vector2.ZERO


## True when the pose keeps it from hopping.
static func is_still(bond: Dictionary) -> bool:
	return pose(bond) in [SLEEP, SIT, MOON]
