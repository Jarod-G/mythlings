class_name CombatUnitView
extends VBoxContainer
## One unit in the replay scene (E2-1, E10-20): the monster over its shadow, on a dark plate its
## element icon and its HP, energy and shield bars, then the icons of its active statuses. Shows values from the log,
## computes nothing.

const PLACEHOLDER_SCENE := preload("res://ui/components/monster_placeholder.tscn")
const HIT_FLASH_SECONDS := 0.15
## How white a hit turns the monster: bright enough to see, never fully white (E10-20b).
const HIT_FLASH_STRENGTH := 0.65
## Visual twins of the attack and ultimate sounds (GDD §8: playable without sound).
const ATTACK_FLASH := Color(1.25, 1.25, 1.25)
const ULTIMATE_FLASH := Color(1.8, 1.5, 0.6)
const ULTIMATE_FLASH_SECONDS := 0.4
## Every unit has this width, whatever its status text says.
const WIDTH := 104.0
## The plate is the element icon and the bars side by side.
const ICON_SIZE := 16.0
const BAR_WIDTH := 76.0
const PLATE_WIDTH := ICON_SIZE + BAR_WIDTH
const HP_HEIGHT := 7.0
const ENERGY_HEIGHT := 4.0
const SHIELD_HEIGHT := 3.0
const SHIELD_COLOR := Color("8fd3ff")
const PLATE_MARGIN := 3.0
## Two layers of it make a soft shadow.
const SHADOW := Color(0, 0, 0, 0.22)
const STATUS_SIZE := 16.0
## The monster dissolves, then the whole unit is gone.
const KO_SECONDS := 0.6
## Monsters are drawn at twice their 48 px frame, an Echo or Titan boss at three times (#721).
const UNIT_SCALE := 2
const BOSS_SCALE := 3
## Empty rows left out above the monster.
const HEADROOM := 8

var placeholder: MonsterPlaceholder
var uid := ""

var _shield_bar: ProgressBar
var _status_row := HBoxContainer.new()
var _plate := StyleBoxFlat.new()
var _statuses: Array = []
var _alive := true
var _boss := false
var _element: Texture2D
var _tween: Tween
var _motion: UnitMotion


func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 1)
	custom_minimum_size.x = WIDTH
	placeholder = PLACEHOLDER_SCENE.instantiate()
	# The bars keep their own width.
	placeholder.size_flags_horizontal = SIZE_SHRINK_CENTER
	add_child(placeholder)
	for bar: Array in [["HpBar", HP_HEIGHT], ["EnergyBar", ENERGY_HEIGHT]]:
		placeholder.get_node(bar[0]).custom_minimum_size = Vector2(BAR_WIDTH, bar[1])
	placeholder.headroom = HEADROOM
	placeholder.display_scale = UNIT_SCALE
	_motion = UnitMotion.new(placeholder.get_node("Body"))
	_shield_bar = ProgressBar.new()
	_shield_bar.custom_minimum_size = Vector2(BAR_WIDTH, SHIELD_HEIGHT)
	_shield_bar.show_percentage = false
	_shield_bar.size_flags_horizontal = SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = SHIELD_COLOR
	_shield_bar.add_theme_stylebox_override("fill", fill)
	add_child(_shield_bar)
	# The bars make room for the element icon on their left.
	for bar: Control in [placeholder.get_node("HpBar"), placeholder.get_node("EnergyBar"),
			_shield_bar]:
		bar.size_flags_horizontal = SIZE_SHRINK_CENTER
		bar.offset_transform_enabled = true
		bar.offset_transform_position.x = ICON_SIZE / 2.0
	_status_row.custom_minimum_size.y = STATUS_SIZE
	_status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_status_row)
	_plate.bg_color = Color(UiPalette.OUTLINE, 0.75)
	_plate.border_color = Color(UiPalette.FRAME, 0.7)
	_plate.set_border_width_all(1)
	_plate.set_corner_radius_all(4)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sort_children.connect(queue_redraw, CONNECT_DEFERRED)


## Shows `unit`, a ReplayTimeline unit entry. `element_id` may be "" when unknown.
func show_unit(unit_uid: String, unit: Dictionary, element_id: String) -> void:
	uid = unit_uid
	placeholder.element_id = element_id
	placeholder.usual_colours = unit.get("side", "player") != "player"
	placeholder.monster_id = unit["monster_id"]
	_element = ElementBadge.icon(element_id)
	_hide_corner_icon()
	get_effects().hollow = UnitLooks.shared().is_hollow(unit["monster_id"])
	refresh(unit, false)


## Updates the bars and statuses from `unit`. `animate` plays the KO fade instead of hiding at once.
func refresh(unit: Dictionary, animate: bool, speed: float = 1.0) -> void:
	placeholder.set_hp(unit["hp"], unit["max_hp"])
	placeholder.set_energy(unit["energy"], unit["max_energy"])
	_shield_bar.value = MonsterPlaceholder.ratio_percent(unit["shield"], unit["max_hp"])
	_shield_bar.modulate.a = 1.0 if unit["shield"] > 0 else 0.0
	_statuses = unit["statuses"].duplicate()
	_show_statuses()
	if _alive and not unit["alive"]:
		_alive = false
		_play_ko(animate, speed)


## Draws the unit as a boss (#679): a picture BOSS_SCALE times bigger, and no HP bar of its own
## (the boss bar shows it).
func make_boss() -> void:
	_boss = true
	placeholder.display_scale = BOSS_SCALE
	_hide_corner_icon()
	placeholder.get_node("HpBar").hide()
	queue_redraw()


func is_boss() -> bool:
	return _boss


## Brief white flash and shake when the unit takes a hit, after `delay` seconds (at x1). Not
## `bright` (see `FlashBudget`): the shake only.
func flash(speed: float = 1.0, delay: float = 0.0, bright: bool = true) -> void:
	if not _alive:
		return
	_restart_tween()
	if delay > 0.0:
		_tween.tween_interval(delay / speed)
		_tween.tween_callback(placeholder.play.bind("hit"))
	else:
		placeholder.play("hit")
		if bright:
			get_effects().flash = HIT_FLASH_STRENGTH
	if bright:
		_tween.tween_property(get_effects(), "flash", 0.0, HIT_FLASH_SECONDS / speed) \
				.from(HIT_FLASH_STRENGTH)
	elif delay <= 0.0:
		_tween.kill()
	_motion.recoil(speed, delay)


## Toward `direction` and back, for a basic attack.
func lunge(direction: Vector2, speed: float = 1.0) -> void:
	if _alive:
		_motion.lunge(direction, speed)


## The cue of a heal or a shield received.
func react(type: String, speed: float = 1.0, delay: float = 0.0, bright: bool = true) -> void:
	if not _alive:
		return
	if type == "heal":
		_motion.heal(speed, delay, bright)
	else:
		_motion.shield(speed, delay, bright)


## Ends every animation at once (skip to result).
func settle() -> void:
	if _tween:
		_tween.kill()
	placeholder.modulate = Color.WHITE
	get_effects().flash = 0.0
	_motion.settle()
	if not _alive:
		get_effects().dissolve = 1.0
		modulate.a = 0.0


## Brief glow when the unit starts a basic attack (`ultimate` false) or casts its ultimate.
func act(ultimate: bool, speed: float = 1.0, bright: bool = true) -> void:
	if not _alive:
		return
	_restart_tween()
	placeholder.play("cast" if ultimate else "attack")
	if bright:
		placeholder.modulate = ULTIMATE_FLASH if ultimate else ATTACK_FLASH
		var seconds := ULTIMATE_FLASH_SECONDS if ultimate else HIT_FLASH_SECONDS
		_tween.tween_property(placeholder, "modulate", Color.WHITE, seconds / speed)
	else:
		_tween.kill()
	if ultimate:
		_motion.wind_up(speed)


func get_motion() -> UnitMotion:
	return _motion


## The monster's picture, for aiming a lunge.
func get_picture() -> Control:
	return placeholder.get_node("Body")


func get_effects() -> MonsterEffects:
	return placeholder.effects


func is_alive() -> bool:
	return _alive


func get_shield_percent() -> float:
	return _shield_bar.value


func get_statuses() -> Array:
	return _statuses.duplicate()


func get_status_icons() -> Array:
	return _status_row.get_children()


## The plate behind the bars and the monster's shadow, drawn under the children.
func _draw() -> void:
	var big := placeholder.display_scale
	var feet := placeholder.position \
			+ Vector2(placeholder.size.x / 2.0, (44.0 - HEADROOM) * big)
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, 22.0 * big, SHADOW)
	draw_circle(Vector2.ZERO, 16.0 * big, SHADOW)
	draw_set_transform(Vector2.ZERO)
	var hp: Control = placeholder.get_node("EnergyBar" if is_boss() else "HpBar")
	var top := placeholder.position.y + hp.position.y
	var bottom := _shield_bar.position.y + _shield_bar.size.y
	var left := (size.x - PLATE_WIDTH) / 2.0
	draw_style_box(_plate, Rect2(left, top, PLATE_WIDTH, bottom - top).grow(PLATE_MARGIN))
	if _element:
		var middle := floorf((top + bottom - ICON_SIZE) / 2.0)
		draw_texture_rect(_element, Rect2(left - 1.0, middle, ICON_SIZE, ICON_SIZE), false)


## The element shows beside the bars instead of over the sprite.
func _hide_corner_icon() -> void:
	if placeholder.get_corner_icon():
		placeholder.get_corner_icon().hide()


## One icon per active status; its name is the tooltip.
func _show_statuses() -> void:
	for icon in _status_row.get_children():
		_status_row.remove_child(icon)
		icon.queue_free()
	for status: String in _statuses:
		var icon := TextureRect.new()
		icon.texture = UiIcons.texture("status_" + status)
		icon.tooltip_text = tr("ui.combat.status.%s" % status)
		_status_row.add_child(icon)


func _play_ko(animate: bool, speed: float) -> void:
	placeholder.play("ko")
	_motion.settle()
	if not animate or not is_inside_tree():
		get_effects().dissolve = 1.0
		modulate.a = 0.0
		return
	_restart_tween()
	_tween.tween_property(get_effects(), "dissolve", 1.0, KO_SECONDS / speed)
	_tween.tween_property(self, "modulate:a", 0.0, 0.0)


func _restart_tween() -> void:
	if _tween:
		_tween.kill()
	# A cut animation leaves nothing behind.
	placeholder.modulate = Color.WHITE
	get_effects().flash = 0.0
	_tween = create_tween()
