class_name WearerPortrait
extends PanelContainer
## The round portrait of the monster wearing a unique relic (#1031). Hidden when nobody does.

var _picture := TextureRect.new()


func _init(side := 32) -> void:
	custom_minimum_size = Vector2(side, side)
	size = custom_minimum_size
	mouse_filter = MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color("3b2250")
	box.border_color = UiPalette.GOLD
	box.set_border_width_all(2)
	box.set_corner_radius_all(int(side / 2.0))
	box.set_content_margin_all(2)
	add_theme_stylebox_override("panel", box)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_picture)
	hide()


## The monster wearing the unique relic `id`, "" none.
static func wearer_of(state: PlayerState, id: String) -> String:
	for monster_id in state.get_monster_ids():
		for relic: Variant in state.get_monster(monster_id)["relics"]:
			if relic != null and relic.get("unique") == id:
				return monster_id
	return ""


func show_monster(monster_id: String) -> void:
	visible = monster_id != ""
	if visible:
		_picture.texture = MonsterSprites.portrait_texture(monster_id, MonsterSprites.SPRITES_DIR,
				true, MonsterSprites.shows_rare(monster_id), MonsterSprites.form_of(monster_id))
