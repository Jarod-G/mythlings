class_name Avatars
extends RefCounted
## The portraits a player chooses from (E10-18), by `PlayerProfile` avatar index: starter monsters,
## shown in a round button. Display only.

const MONSTERS: Array[String] = ["ember_fox", "granite_ram", "reef_hippocamp", "moss_toad"]


static func texture(index: int) -> Texture2D:
	var frames := MonsterSprites.frames_for(MONSTERS[clampi(index, 0, MONSTERS.size() - 1)])
	return frames.get_frame_texture(&"idle", 0) if frames else null


## Puts avatar `index` in a round button.
static func show_on(button: Button, index: int) -> void:
	button.theme_type_variation = &"RoundButton"
	button.icon = texture(index)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
