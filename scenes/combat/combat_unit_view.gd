class_name CombatUnitView
extends VBoxContainer
## One unit in the replay scene (E2-1): the monster placeholder with its HP and energy bars, a
## shield bar and its active statuses. Shows values from the log, computes nothing.

const PLACEHOLDER_SCENE := preload("res://ui/components/monster_placeholder.tscn")
const HIT_FLASH_SECONDS := 0.15
## Visual twins of the attack and ultimate sounds (GDD §8: playable without sound).
const ATTACK_FLASH := Color(1.25, 1.25, 1.25)
const ULTIMATE_FLASH := Color(1.8, 1.5, 0.6)
const ULTIMATE_FLASH_SECONDS := 0.4
## Every unit has this width, whatever its status text says.
const WIDTH := 96.0
## The monster dissolves, then the whole unit is gone.
const KO_SECONDS := 0.6

var placeholder: MonsterPlaceholder
var uid := ""

var _shield_bar: ProgressBar
var _status_label: Label
var _statuses: Array = []
var _alive := true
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
	_motion = UnitMotion.new(placeholder.get_node("Body"))
	_shield_bar = ProgressBar.new()
	_shield_bar.custom_minimum_size = Vector2(48, 3)
	_shield_bar.show_percentage = false
	_shield_bar.size_flags_horizontal = SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiPalette.TEXT_DIM
	_shield_bar.add_theme_stylebox_override("fill", fill)
	add_child(_shield_bar)
	_status_label = Label.new()
	_status_label.theme_type_variation = &"SmallLabel"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.clip_text = true
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_status_label)


## Shows `unit`, a ReplayTimeline unit entry. `element_id` may be "" when unknown.
func show_unit(unit_uid: String, unit: Dictionary, element_id: String) -> void:
	uid = unit_uid
	placeholder.element_id = element_id
	placeholder.monster_id = unit["monster_id"]
	get_effects().hollow = UnitLooks.shared().is_hollow(unit["monster_id"])
	refresh(unit, false)


## Updates the bars and statuses from `unit`. `animate` plays the KO fade instead of hiding at once.
func refresh(unit: Dictionary, animate: bool, speed: float = 1.0) -> void:
	placeholder.set_hp(unit["hp"], unit["max_hp"])
	placeholder.set_energy(unit["energy"], unit["max_energy"])
	_shield_bar.value = MonsterPlaceholder.ratio_percent(unit["shield"], unit["max_hp"])
	_shield_bar.modulate.a = 1.0 if unit["shield"] > 0 else 0.0
	_statuses = unit["statuses"].duplicate()
	var names := PackedStringArray()
	for status: String in _statuses:
		names.append(tr("ui.combat.status.%s" % status))
	_status_label.text = " ".join(names)
	if _alive and not unit["alive"]:
		_alive = false
		_play_ko(animate, speed)


## Brief white flash and shake when the unit takes a hit, after `delay` seconds (at x1).
func flash(speed: float = 1.0, delay: float = 0.0) -> void:
	if not _alive:
		return
	_restart_tween()
	if delay > 0.0:
		_tween.tween_interval(delay / speed)
		_tween.tween_callback(placeholder.play.bind("hit"))
	else:
		placeholder.play("hit")
		get_effects().flash = 1.0
	_tween.tween_property(get_effects(), "flash", 0.0, HIT_FLASH_SECONDS / speed).from(1.0)
	_motion.recoil(speed, delay)


## Toward `direction` and back, for a basic attack.
func lunge(direction: Vector2, speed: float = 1.0) -> void:
	if _alive:
		_motion.lunge(direction, speed)


## The cue of a heal or a shield received.
func react(type: String, speed: float = 1.0, delay: float = 0.0) -> void:
	if not _alive:
		return
	if type == "heal":
		_motion.heal(speed, delay)
	else:
		_motion.shield(speed, delay)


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
func act(ultimate: bool, speed: float = 1.0) -> void:
	if not _alive:
		return
	_restart_tween()
	placeholder.play("cast" if ultimate else "attack")
	placeholder.modulate = ULTIMATE_FLASH if ultimate else ATTACK_FLASH
	var seconds := ULTIMATE_FLASH_SECONDS if ultimate else HIT_FLASH_SECONDS
	_tween.tween_property(placeholder, "modulate", Color.WHITE, seconds / speed)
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
