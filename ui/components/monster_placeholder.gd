@tool
class_name MonsterPlaceholder
extends VBoxContainer
## A monster on screen: its animated sprite when `monster_<id>_idle.png` exists (E8-2),
## with the element icon in its corner, otherwise the element badge (E2-3), above an HP bar and an energy bar. The bars show the
## ratio current / max as 0 to 100; the values come from the combat log (contract C1 `hp` /
## `max_hp`, `energy` / `max_energy`). Display only.

@export var element_id := "":
	set(value):
		element_id = value
		if is_node_ready():
			_badge.element_id = value
			_refresh_icon()

@export var monster_id := "":
	set(value):
		monster_id = value
		if is_node_ready():
			_refresh_sprite()

## Folder the sprite strips are read from (tests point it at fixtures).
var sprites_dir := MonsterSprites.SPRITES_DIR

## Set for a monster that is not the player's: never rare colours. Before `monster_id`.
var usual_colours := false
## The `AwakenedForm.Stage` of a monster with `usual_colours`: the Arena rival (#889).
var rival_form := 0

## A whole multiple of the usual picture size, for a boss (#679).
var display_scale := 1:
	set(value):
		display_scale = value
		if is_node_ready():
			_size_body()
			_refresh_sprite()

## Empty rows of the frame left out above the monster, so that a fight fits two rows (#721).
var headroom := 0:
	set(value):
		headroom = value
		if is_node_ready():
			_size_body()
			_refresh_sprite()

## Combat effects of this monster: its badge, sprite and element icon, not its bars.
var effects := MonsterEffects.new()

var _icon: TextureRect

@onready var _badge: ElementBadge = $Body/Badge
@onready var _sprite: AnimatedSprite2D = $Body/Sprite
@onready var _hp_bar: ProgressBar = $HpBar
@onready var _energy_bar: ProgressBar = $EnergyBar


func _ready() -> void:
	_badge.element_id = element_id
	$Body.material = effects
	_badge.use_parent_material = true
	_sprite.use_parent_material = true
	_sprite.animation_finished.connect(_on_animation_finished)
	$Body.resized.connect(_centre_sprite)
	_size_body()
	_centre_sprite()
	_refresh_sprite()


func _size_body() -> void:
	$Body.custom_minimum_size = Vector2(MonsterSprites.FRAME_SIZE,
			MonsterSprites.FRAME_SIZE - headroom) * display_scale


## The sprite stands in the middle of its body, which a fight stretches to the bar width.
func _centre_sprite() -> void:
	_sprite.position.x = $Body.size.x / 2.0


func set_hp(hp: int, max_hp: int) -> void:
	_hp_bar.value = ratio_percent(hp, max_hp)


func set_energy(energy: int, max_energy: int) -> void:
	_energy_bar.value = ratio_percent(energy, max_energy)


func get_hp_percent() -> float:
	return _hp_bar.value


func get_energy_percent() -> float:
	return _energy_bar.value


## True when the real sprite is shown, false when the element badge is.
func has_sprite() -> bool:
	return _sprite.visible


## Plays a C2 animation (`attack`, `cast`, `hit`, `ko`…); falls back to `idle` when the
## monster has no strip for it. Does nothing on the badge.
func play(anim: String) -> void:
	if not has_sprite():
		return
	_sprite.play(anim if _sprite.sprite_frames.has_animation(anim) else "idle")


func get_animation() -> String:
	return String(_sprite.animation) if has_sprite() else ""


## The element icon shown over the sprite, null while the badge is shown.
func get_corner_icon() -> TextureRect:
	return _icon


## `value / max_value` as 0 to 100, clamped; 0 when `max_value` is not positive.
static func ratio_percent(value: int, max_value: int) -> float:
	if max_value <= 0:
		return 0.0
	return clampf(100.0 * value / max_value, 0.0, 100.0)


func _refresh_sprite() -> void:
	var frames: SpriteFrames = null
	if monster_id != "":
		frames = MonsterSprites.frames_for(monster_id, sprites_dir,
				not usual_colours and MonsterSprites.shows_rare(monster_id),
				rival_form if usual_colours else MonsterSprites.form_of(monster_id))
	_sprite.sprite_frames = frames
	var factor := MonsterDisplay.scale_of(monster_id)
	_sprite.scale = Vector2.ONE * factor * display_scale
	# Scaled about the feet: the bottom row stays where it was.
	_sprite.position.y = display_scale * (MonsterSprites.FRAME_SIZE
			- (MonsterSprites.FRAME_SIZE / 2.0 - MonsterSprites.FEET_GAP) * factor - headroom)
	_sprite.visible = frames != null
	_badge.visible = frames == null
	if frames:
		_sprite.play("idle")
	_refresh_icon()


func _refresh_icon() -> void:
	if _icon:
		_icon.free()
		_icon = null
	if _sprite.visible:
		_icon = ElementBadge.make_corner_icon(element_id)
		_icon.use_parent_material = true
		$Body.add_child(_icon)


## A one-shot animation goes back to `idle`; `ko` holds its last frame.
func _on_animation_finished() -> void:
	if _sprite.animation != &"ko":
		_sprite.play("idle")
