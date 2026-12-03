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
}

const MUSIC := {
	&"menu": "res://assets/audio/music/menu.ogg",
	&"combat": "res://assets/audio/music/combat.ogg",
}

## Vibration lengths in milliseconds, Android only (feel, not balance).
const VIBRATE_ULTIMATE_MS := 40
const VIBRATE_KO_MS := 60
const VIBRATE_VICTORY_MS := 150


## `{"sfx": StringName, "vibrate_ms": int}` for `event`. `sfx` is `&""` when the event is silent.
static func for_event(event: Dictionary) -> Dictionary:
	match event.get("type", ""):
		"action":
			return _cue(&"attack")
		"ultimate":
			return _cue(&"ultimate", VIBRATE_ULTIMATE_MS)
		"damage":
			return _cue(&"hit" if int(event.get("amount", 0)) > 0 else &"")
		"death":
			return _cue(&"ko", VIBRATE_KO_MS)
		"end":
			if event.get("winner", "") == "player":
				return _cue(&"victory", VIBRATE_VICTORY_MS)
			return _cue(&"defeat")
	return _cue(&"")


static func _cue(sfx: StringName, vibrate_ms: int = 0) -> Dictionary:
	return {"sfx": sfx, "vibrate_ms": vibrate_ms}
