class_name CaptureReveal
extends ColorRect
## A new capture as a moment (E10-57): over a dimmed screen the monster is a small black shape that
## wobbles and grows, bursts in a glow of its own and sparkles, then shows in close-up with its name, its
## rarity and "Nouveau !", with its cry; "Suivant" fades in last. Several captures play in a row;
## a tap skips to the end of the one shown. With reduced motion it is a plain fade. Display only:
## the captures come from the core result. Rare colours unlocked (E4, #736), by a new monster or a
## duplicate, show the same way under their own title, with gold sparkles and a second sound.

## Played once everything has been shown and "Suivant" was pressed.
signal finished

const DIM := Color(0.04, 0.03, 0.05, 0.94)
const CLOSE_UP := Vector2(192, 192)
const SILHOUETTE_SECONDS := 1.4
const BURST_SECONDS := 0.2
const FADE_SECONDS := 0.3
## The shape before the burst is nearly black.
const SHAPE := Color(0.1, 0.09, 0.12)

var _monsters: Array[Dictionary] = []
var _index := -1
var _portrait := MonsterPortrait.new()
var _wobble: Tween
var _banner := VBoxContainer.new()
var _new := Label.new()
var _name := Label.new()
var _rarity := Label.new()
var _next := Button.new()
var _tween: Tween
var _catalog: MonsterCatalog
var _budget := FlashBudget.new()
var _done := false  # the monster shown is at its end state


func _ready() -> void:
	color = DIM
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	gui_input.connect(_on_input)
	_catalog = MonsterCatalog.load_from(DataLoader.new())
	var stage := CenterContainer.new()
	stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stage.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(stage)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 12)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	stage.add_child(column)
	_portrait.custom_minimum_size = CLOSE_UP
	_portrait.size_flags_horizontal = SIZE_SHRINK_CENTER
	_portrait.pivot_offset = CLOSE_UP / 2.0
	column.add_child(_portrait)
	_banner.add_theme_constant_override("separation", 2)
	_banner.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(_banner)
	_new.text = tr("ui.reward.new")
	_new.theme_type_variation = &"TitleLabel"
	_new.add_theme_color_override("font_color", UiPalette.GOLD)
	_name.theme_type_variation = &"SectionLabel"
	_rarity.theme_type_variation = &"SmallLabel"
	for label: Label in [_new, _name, _rarity]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_banner.add_child(label)
	_next.text = tr("ui.reveal.next")
	_next.theme_type_variation = &"PrimaryButton"
	_next.custom_minimum_size = Vector2(240, 56)
	_next.size_flags_horizontal = SIZE_SHRINK_CENTER
	_next.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_next.pressed.connect(_advance)
	_next.hide()
	add_child(_next)
	_next.anchor_left = 0.5
	_next.anchor_right = 0.5
	_next.anchor_top = 1.0
	_next.anchor_bottom = 1.0
	_next.offset_left = -120.0
	_next.offset_right = 120.0
	_next.offset_top = -88.0
	_next.offset_bottom = -32.0
	hide()
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree()))
	set_process(false)


## Shows each of `captures` (the "capture" entries of a result) that is a new monster, one after
## the other. Nothing shows, and `finished` is not sent, when none is new.
func play(captures: Array) -> bool:
	_monsters.clear()
	for entry: Dictionary in captures:
		if _is_shown(entry):
			_monsters.append(entry)
	if _monsters.is_empty():
		return false
	_index = -1
	show()
	move_to_front()
	_advance()
	queue_redraw()
	return true


## How many reveals this result holds.
static func count_new(captures: Array) -> int:
	return captures.filter(_is_shown).size()


static func _is_shown(entry: Dictionary) -> bool:
	return entry.get("kind", "capture") == "capture" \
			and (entry.get("new", false) or entry.get("rare_unlocked", false))


func get_next_button() -> Button:
	return _next


func get_portrait() -> MonsterPortrait:
	return _portrait


func get_index_shown() -> int:
	return _index


## True once the monster shown is complete and "Suivant" can be pressed.
func is_done() -> bool:
	return _done


func get_title_text() -> String:
	return _new.text


func get_name_text() -> String:
	return _name.text


func get_rarity_text() -> String:
	return _rarity.text


## Ends the animation of the monster shown at once: the real monster, its banner and "Suivant".
func skip() -> void:
	if not _done and _index >= 0:
		_finish_monster(false)


## Goes to the next monster, or ends the reveal after the last.
func _advance() -> void:
	if _index >= 0 and not _done:
		return
	_index += 1
	if _index >= _monsters.size():
		hide()
		finished.emit()
		return
	_start_monster(_monsters[_index])


func _start_monster(entry: Dictionary) -> void:
	_done = false
	_kill_tweens()
	var definition := _catalog.get_def(entry["monster_id"])
	_new.text = tr("ui.reveal.rare" if entry.get("rare_unlocked", false) else "ui.reward.new")
	_name.text = tr("monster.%s.name" % definition.id)
	_rarity.text = tr("rarity.%s.name" % definition.rarity)
	_banner.modulate.a = 0.0
	_next.modulate.a = 0.0
	_next.show()
	_next.disabled = true
	_portrait.rotation = 0.0
	if Motion.is_reduced():
		_portrait.show_monster(definition.id, definition.element, true)
		_portrait.scale = Vector2.ONE
		_portrait.modulate = Color(1, 1, 1, 0)
		_tween = create_tween()
		_tween.tween_property(_portrait, "modulate:a", 1.0, FADE_SECONDS)
		_tween.tween_callback(_finish_monster.bind(false))
		return
	_portrait.show_monster(definition.id, definition.element, false)
	_portrait.modulate = SHAPE
	_portrait.scale = Vector2.ONE * 0.3
	_tween = create_tween()
	_tween.set_parallel()
	_tween.tween_property(_portrait, "scale", Vector2.ONE * 0.95, SILHOUETTE_SECONDS) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_wobble = create_tween().set_loops(int(SILHOUETTE_SECONDS / 0.28))
	for angle: float in [-0.12, 0.12]:
		_wobble.tween_property(_portrait, "rotation", angle, 0.14)
	_tween.chain().tween_callback(_finish_monster.bind(true))


## The burst, then the real monster: `animated` plays the flash, the sparkles and the cry.
func _finish_monster(animated: bool) -> void:
	_kill_tweens()
	var entry := _monsters[_index]
	var definition := _catalog.get_def(entry["monster_id"])
	_portrait.rotation = 0.0
	_portrait.scale = Vector2.ONE
	_portrait.modulate = Color.WHITE
	_portrait.show_monster(definition.id, definition.element, true)
	_done = true
	if animated:
		_burst()
	elif entry.get("rare_unlocked", false):
		Motion.sparkle(_portrait)
	var audio := AudioDirector.of(self)
	if audio:
		audio.play_cry(definition.id)
		if entry.get("rare_unlocked", false):
			audio.play_sfx(&"level_up")
	_tween = create_tween().set_parallel()
	_tween.tween_property(_banner, "modulate:a", 1.0, FADE_SECONDS)
	_tween.tween_property(_next, "modulate:a", 1.0, FADE_SECONDS).set_delay(FADE_SECONDS)
	_tween.chain().tween_callback(func() -> void: _next.disabled = false)
	if Motion.is_reduced():
		_next.disabled = false


func _kill_tweens() -> void:
	for running: Tween in [_tween, _wobble]:
		if running:
			running.kill()


## The monster itself lights up briefly (never the screen), within the flash budget, and sparkles.
func _burst() -> void:
	if _budget.allow():
		_portrait.modulate = Color(2.2, 2.2, 2.2)
		create_tween().tween_property(_portrait, "modulate", Color.WHITE, BURST_SECONDS)
	Motion.sparkle(_portrait)


func _process(_delta: float) -> void:
	queue_redraw()


## A soft glow behind the monster, so that the black shape reads on the dark.
func _draw() -> void:
	if not visible:
		return
	var middle := _portrait.get_global_rect().get_center() - global_position
	for ring: Array in [[150.0, 0.06], [118.0, 0.09], [86.0, 0.12]]:
		draw_circle(middle, ring[0], Color(UiPalette.GOLD, ring[1]))


func _on_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
		skip()
