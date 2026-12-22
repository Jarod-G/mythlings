class_name AudioCues
extends RefCounted
## Maps a contract C1 log event to the sound and vibration it plays (E8-5). Display feedback
## only: every cue here also has a visual in the replay scene (GDD §8).

const SFX := {
	&"ui_click": "res://assets/audio/sfx/ui_click.ogg",
	&"ui_toggle": "res://assets/audio/sfx/ui_toggle.ogg",
	&"attack": "res://assets/audio/sfx/attack.ogg",
	&"hit": "res://assets/audio/sfx/hit.ogg",
	&"ultimate": "res://assets/audio/sfx/ultimate.ogg",
	&"ko": "res://assets/audio/sfx/ko.ogg",
	&"victory": "res://assets/audio/sfx/victory.ogg",
	&"defeat": "res://assets/audio/sfx/defeat.ogg",
	&"capture": "res://assets/audio/sfx/capture.wav",
	&"crit": "res://assets/audio/sfx/crit.ogg",
	&"heal": "res://assets/audio/sfx/heal.ogg",
	&"shield": "res://assets/audio/sfx/shield.ogg",
	&"level_up": "res://assets/audio/sfx/level_up.ogg",
	&"coins": "res://assets/audio/sfx/coins.ogg",
}

## Loudness of a cue against the others, in decibels (mix, not balance): a critical stands out,
## heals and shields stay under the hits.
const GAIN_DB := {&"crit": 3.0, &"heal": -8.0, &"shield": -8.0}

const MUSIC := {
	&"menu": "res://assets/audio/music/menu.ogg",
	&"combat": "res://assets/audio/music/combat.ogg",
	# One per campaign region, and one for the Titan, the Echo and the Guardians (#738).
	&"amber_dunes": "res://assets/audio/music/dunes.ogg",
	&"deep_archipelago": "res://assets/audio/music/archipelago.ogg",
	&"forest_lanterns": "res://assets/audio/music/forest.ogg",
	&"granite_forges": "res://assets/audio/music/forges.ogg",
	&"boss": "res://assets/audio/music/boss.ogg",
}

## One short cry per lineage.
const CRIES := {
	"totem_beast": "res://assets/audio/sfx/cries/totem_beast.ogg",
	"colossus": "res://assets/audio/sfx/cries/colossus.ogg",
	"wandering_spirit": "res://assets/audio/sfx/cries/wandering_spirit.ogg",
	"sylph": "res://assets/audio/sfx/cries/sylph.ogg",
	"drac": "res://assets/audio/sfx/cries/drac.ogg",
	"hollow": "res://assets/audio/sfx/cries/hollow.ogg",
}

## Vibration lengths in milliseconds, Android only (feel, not balance).
const VIBRATE_ULTIMATE_MS := 40
const VIBRATE_KO_MS := 60
const VIBRATE_VICTORY_MS := 150


## The pitch of a monster's cry (0.85 to 1.35), the same one every time.
static func pitch_of(monster_id: String) -> float:
	return 0.85 + float(absi(monster_id.hash()) % 51) / 100.0


## `{"sfx": StringName, "vibrate_ms": int}` for `event`. `sfx` is `&""` when the event is silent.
static func for_event(event: Dictionary) -> Dictionary:
	match event.get("type", ""):
		"action":
			return _cue(&"attack")
		"ultimate":
			return _cue(&"ultimate", VIBRATE_ULTIMATE_MS)
		"damage":
			if int(event.get("amount", 0)) <= 0:
				return _cue(&"")
			return _cue(&"crit" if event.get("crit", false) else &"hit")
		"heal", "shield":
			return _cue(StringName(event["type"]) if int(event.get("amount", 0)) > 0 else &"")
		"death":
			return _cue(&"ko", VIBRATE_KO_MS)
		"end":
			if event.get("winner", "") == "player":
				return _cue(&"victory", VIBRATE_VICTORY_MS)
			return _cue(&"defeat")
	return _cue(&"")


static func _cue(sfx: StringName, vibrate_ms: int = 0) -> Dictionary:
	return {"sfx": sfx, "vibrate_ms": vibrate_ms}
