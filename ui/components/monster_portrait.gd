class_name MonsterPortrait
extends Control
## A still portrait of a monster: its sprite when there is one, otherwise its element badge. A
## monster the player does not own shows as a grey silhouette (GDD §8, closure). Display only.

const SILHOUETTE := UiPalette.MUTED
const MARK_SIZE := 24
## Large portraits: the 48 px sprite at twice its size, so its pixels stay square.
const LARGE := Vector2(96, 96)

## Folder the sprite strips are read from (tests point it at fixtures).
var sprites_dir := MonsterSprites.SPRITES_DIR

var _element := ""
var _owned := false
var _badge := ElementBadge.new()
var _sprite := TextureRect.new()


func _init() -> void:
	custom_minimum_size = Vector2(48, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Control in [_badge, _sprite]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		child.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(child)
	_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED


func show_monster(monster_id: String, element_id: String, owned: bool) -> void:
	_element = element_id
	_owned = owned
	var frames := MonsterSprites.frames_for(monster_id, sprites_dir)
	var texture: Texture2D = frames.get_frame_texture(&"idle", 0) if frames else null
	if texture and not owned:
		texture = silhouette_of(texture)
	_sprite.texture = texture
	_sprite.visible = texture != null
	_badge.element_id = element_id
	_badge.visible = texture == null and owned
	queue_redraw()


func is_silhouette() -> bool:
	return not _owned


## True when a sprite is shown (its silhouette for a monster not owned).
func has_sprite() -> bool:
	return _sprite.visible


## `texture` with every visible pixel painted in the silhouette grey.
static func silhouette_of(texture: Texture2D) -> Texture2D:
	var image := texture.get_image()
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			var alpha := image.get_pixel(x, y).a
			image.set_pixel(x, y, Color(SILHOUETTE, alpha))
	return ImageTexture.create_from_image(image)


## Without a sprite, an unknown monster is its element's frame shape in grey, with a question mark.
func _draw() -> void:
	if _owned or _sprite.visible:
		return
	var rect := Rect2(Vector2.ZERO, size).grow(-ElementBadge.BORDER_WIDTH)
	var shape: String = ElementBadge.SHAPES.get(_element, "square")
	draw_colored_polygon(ElementBadge.shape_points(shape, rect), SILHOUETTE)
	var font := get_theme_default_font()
	var center := ElementBadge.icon_center(shape, rect)
	draw_string(font, Vector2(0, center.y + MARK_SIZE * 0.35), "?", HORIZONTAL_ALIGNMENT_CENTER,
			size.x, MARK_SIZE, UiPalette.BACKGROUND)
