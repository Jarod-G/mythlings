class_name Avatars
extends RefCounted
## The portraits a player chooses from (E10-18, E10-35), by `PlayerProfile` avatar index: the four
## starter monsters, free for everyone, then one per other monster in `monsters.csv` order, for
## those who own it. Shown in a round button. Display only.

const STARTERS: Array[String] = ["ember_fox", "granite_ram", "reef_hippocamp", "moss_toad"]

static var _ids: Array[String] = []


## Monster ids by avatar index. Indexes never move: the file only grows at its end.
static func monsters() -> Array[String]:
	if _ids.is_empty():
		_ids.assign(STARTERS)
		for id in MonsterCatalog.load_from(DataLoader.new()).ids_in_file_order():
			if not id in _ids:
				_ids.append(id)
	return _ids


## True if the player may choose avatar `index`: a starter, or a monster they own.
static func is_available(state: PlayerState, index: int) -> bool:
	return index >= 0 and index < monsters().size() \
			and (index < STARTERS.size() or state.owns(monsters()[index]))


static func texture(index: int) -> Texture2D:
	var id: String = monsters()[clampi(index, 0, monsters().size() - 1)]
	return MonsterSprites.portrait_texture(id, MonsterSprites.SPRITES_DIR, true,
			MonsterSprites.shows_rare(id), MonsterSprites.form_of(id))


## Puts avatar `index` in a round button.
static func show_on(button: Button, index: int) -> void:
	button.theme_type_variation = &"RoundButton"
	button.icon = texture(index)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
