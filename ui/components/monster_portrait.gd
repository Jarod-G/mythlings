class_name MonsterPortrait
extends Control
## A still portrait of a monster: its sprite when there is one, otherwise its element badge. A
## monster the player does not own shows as a grey silhouette (GDD §8, closure). An owned one
## breathes (E10-12). Display only.

const SILHOUETTE := UiPalette.MUTED
const MARK_SIZE := 24
## Large portraits: the 48 px sprite at twice its size, so its pixels stay square.
const LARGE := Vector2(96, 96)

## Folder the sprite strips are read from (tests point it at fixtures).
var sprites_dir := MonsterSprites.SPRITES_DIR

## Set for a monster that is not the player's (enemy, boss, another player): never rare colours.
var usual_colours := false
## Set to show the rare colours whatever the player owns or chose (the weekly hunt, #793).
var rare_preview := false
## An `AwakenedForm.Stage` to draw whatever the player has (the awakening show), -1 for the player's.
var form_preview := -1

var _owned := false
var _badge := ElementBadge.new()
var _sprite := TextureRect.new()


func _ready() -> void:
	_breathe()


func _init() -> void:
	custom_minimum_size = Vector2(48, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Control in [_badge, _sprite]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		child.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(child)
	# Scaled and breathing from the feet, so that every monster stays on the same ground line.
	_sprite.resized.connect(func() -> void:
		_sprite.pivot_offset = Vector2(_sprite.size.x / 2.0, _ground_height()))
	_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED


func show_monster(monster_id: String, element_id: String, owned: bool) -> void:
	_owned = owned
	var rare := rare_preview \
			or (owned and not usual_colours and MonsterSprites.shows_rare(monster_id))
	var form := form_preview
	if form < 0:
		form = MonsterSprites.form_of(monster_id) if owned and not usual_colours else 0
	var texture := MonsterSprites.portrait_texture(monster_id, sprites_dir, false, rare, form)
	if texture and not owned:
		texture = silhouette_of(texture)
	_sprite.texture = texture
	_sprite.scale = Vector2.ONE * MonsterDisplay.scale_of(monster_id)
	_sprite.visible = texture != null
	_badge.element_id = element_id
	_badge.visible = texture == null and owned
	_breathe()
	queue_redraw()


func is_silhouette() -> bool:
	return not _owned


## A happy hop of an owned monster.
func hop() -> void:
	if _owned:
		var picture: Control = _sprite
		if not _sprite.visible:
			picture = _badge
		Motion.hop(picture)


## The jump of a tapped monster, with its landing squash.
func jump() -> void:
	if _owned:
		Motion.jump(_sprite if _sprite.visible else _badge)


## Owned monsters breathe; silhouettes stay still.
func _breathe() -> void:
	if _owned and _sprite.visible:
		Motion.breathe(_sprite)
	else:
		Motion.stop_loop(_sprite)


## Height in this portrait of the ground line of its frame (`MonsterSprites.GROUND`).
func _ground_height() -> float:
	var zoom := minf(size.x, size.y) / MonsterSprites.FRAME_SIZE
	return (size.y - MonsterSprites.FRAME_SIZE * zoom) / 2.0 + MonsterSprites.GROUND * zoom


## Height in this portrait of the lowest visible pixel, its bottom when there is no sprite.
func get_feet_height() -> float:
	var texture := _sprite.texture
	if texture == null:
		return size.y
	var picture := texture.get_size()
	var zoom := minf(size.x / picture.x, size.y / picture.y)
	var feet := (size.y - picture.y * zoom) / 2.0 + texture.get_image().get_used_rect().end.y * zoom
	# The display scale grows it from the ground line.
	return _ground_height() + (feet - _ground_height()) * _sprite.scale.y


## The visible pixels of the monster, in this portrait; the whole portrait without a sprite.
func get_visible_rect() -> Rect2:
	var texture := _sprite.texture
	if texture == null:
		return Rect2(Vector2.ZERO, size)
	var picture := texture.get_size()
	var zoom := minf(size.x / picture.x, size.y / picture.y)
	var used := texture.get_image().get_used_rect()
	var rect := Rect2((size - picture * zoom) / 2.0 + Vector2(used.position) * zoom,
			Vector2(used.size) * zoom)
	# The display scale grows it from the ground line.
	var pivot := Vector2(size.x / 2.0, _ground_height())
	return Rect2(pivot + (rect.position - pivot) * _sprite.scale, rect.size * _sprite.scale)


## True when a sprite is shown (its silhouette for a monster not owned).
func has_sprite() -> bool:
	return _sprite.visible


## `texture` with every visible pixel painted in the silhouette grey.
static func silhouette_of(texture: Texture2D) -> Texture2D:
	# A copy: headless hands back the very image of the cached texture.
	var image: Image = texture.get_image().duplicate()
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var alpha := image.get_pixel(x, y).a
			image.set_pixel(x, y, Color(SILHOUETTE, alpha))
	return ImageTexture.create_from_image(image)


## Without a sprite, an unknown monster is a grey disc with a question mark.
func _draw() -> void:
	if _owned or _sprite.visible:
		return
	var center := size / 2.0
	draw_circle(center, minf(size.x, size.y) / 2.0 - 2.0, SILHOUETTE)
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, center.y + MARK_SIZE * 0.35), "?", HORIZONTAL_ALIGNMENT_CENTER,
			size.x, MARK_SIZE, UiPalette.BACKGROUND)
