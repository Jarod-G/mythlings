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
	# One per element for the ultimates, and the shield that holds or breaks (#777).
	&"ult_flame": "res://assets/audio/sfx/ult_flame.ogg",
	&"ult_tide": "res://assets/audio/sfx/ult_tide.ogg",
	&"ult_sylve": "res://assets/audio/sfx/ult_sylve.ogg",
	&"ult_rock": "res://assets/audio/sfx/ult_rock.ogg",
	&"ult_storm": "res://assets/audio/sfx/ult_storm.ogg",
	&"ult_frost": "res://assets/audio/sfx/ult_frost.ogg",
	&"ult_light": "res://assets/audio/sfx/ult_light.ogg",
	&"ult_mist": "res://assets/audio/sfx/ult_mist.ogg",
	&"shield_block": "res://assets/audio/sfx/shield_block.ogg",
	&"shield_break": "res://assets/audio/sfx/shield_break.ogg",
	&"victory": "res://assets/audio/sfx/victory.ogg",
	&"defeat": "res://assets/audio/sfx/defeat.ogg",
	&"capture": "res://assets/audio/sfx/capture.wav",
	&"crit": "res://assets/audio/sfx/crit.ogg",
	&"heal": "res://assets/audio/sfx/heal.ogg",
	&"shield": "res://assets/audio/sfx/shield.ogg",
	&"level_up": "res://assets/audio/sfx/level_up.ogg",
	&"coins": "res://assets/audio/sfx/coins.ogg",
	# The awakening show (#891).
	&"awaken_rise": "res://assets/audio/sfx/awaken_rise.ogg",
	&"awaken_burst": "res://assets/audio/sfx/awaken_burst.ogg",
	&"awaken_star": "res://assets/audio/sfx/awaken_star.ogg",
	# The story scenes (#878).
	&"story_fire": "res://assets/audio/sfx/story_fire.ogg",
	&"story_fire_out": "res://assets/audio/sfx/story_fire_out.ogg",
	&"story_mist": "res://assets/audio/sfx/story_mist.ogg",
	&"story_notch": "res://assets/audio/sfx/story_notch.ogg",
	# A footstep of an actor, the click played low (#983).
	&"story_step": "res://assets/audio/sfx/ui_click.ogg",
}

## Loudness of a cue against the others, in decibels (mix, not balance): a critical stands out,
## heals and shields stay under the hits.
const GAIN_DB := {&"crit": 3.0, &"heal": -8.0, &"shield": -8.0,
		&"awaken_burst": -4.0, &"story_step": -12.0}

## Seconds from the start of a file to its loudest moment, to line it up with the impact (#781).
const PEAKS := {&"ult_flame": 0.23, &"ult_tide": 0.03, &"ult_sylve": 0.02, &"ult_rock": 0.11,
		&"ult_storm": 0.21, &"ult_frost": 0.03, &"ult_light": 0.84, &"ult_mist": 0.72,
		&"shield_block": 0.03, &"shield_break": 0.04, &"awaken_burst": 0.12, &"awaken_star": 0.08}

const MUSIC := {
	&"menu": "res://assets/audio/music/menu.ogg",
	&"combat": "res://assets/audio/music/combat.ogg",
	# One per campaign region, and one for the Titan, the Echo and the Guardians (#738).
	&"amber_dunes": "res://assets/audio/music/dunes.ogg",
	&"deep_archipelago": "res://assets/audio/music/archipelago.ogg",
	&"forest_lanterns": "res://assets/audio/music/forest.ogg",
	&"granite_forges": "res://assets/audio/music/forges.ogg",
	&"boss": "res://assets/audio/music/boss.ogg",
	# The camp and quiet story scenes, and the Mist (#878).
	&"fox": "res://assets/audio/music/fox.ogg",
	&"mist_lullaby": "res://assets/audio/music/mist_lullaby.ogg",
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


## How long to wait before `cue` so that its loudest moment falls `impact` seconds from now: none
## for a sound that rises too slowly (the hit never waits) or without a known peak.
static func lead_of(cue: StringName, impact: float) -> float:
	return maxf(0.0, impact - PEAKS[cue]) if PEAKS.has(cue) else 0.0


## `{"sfx": StringName, "vibrate_ms": int}` for `event`. `sfx` is `&""` when the event is silent.
## `element` is the caster's, for an ultimate.
static func for_event(event: Dictionary, element := "") -> Dictionary:
	match event.get("type", ""):
		"action":
			return _cue(&"attack")
		"ultimate":
			var own := StringName("ult_" + element)
			return _cue(own if SFX.has(own) else &"ultimate", VIBRATE_ULTIMATE_MS)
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
