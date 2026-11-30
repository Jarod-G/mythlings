class_name BossBar
extends VBoxContainer
## The wide life bar of an Echo or Titan boss (E10-20), with a notch at each phase threshold and
## the phase reached. Display only: HP and phases come from the combat log.

const BAR_HEIGHT := 14.0
const NOTCH_WIDTH := 3.0

var _name := Label.new()
var _phase := Label.new()
var _bar := ProgressBar.new()
var _thresholds: Array = []


func _init() -> void:
	add_theme_constant_override("separation", 2)
	var header := HBoxContainer.new()
	_name.theme_type_variation = &"SectionLabel"
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_name.clip_text = true
	header.add_child(_name)
	_phase.theme_type_variation = &"SmallLabel"
	header.add_child(_phase)
	add_child(header)
	_bar.custom_minimum_size = Vector2(0, BAR_HEIGHT)
	_bar.show_percentage = false
	_bar.theme_type_variation = &"HpBar"
	_bar.step = 0.0
	_bar.draw.connect(_draw_notches)
	add_child(_bar)
	hide()


## `thresholds` are the HP shares (0 to 1) where a new phase starts; none for a boss without
## phases.
func show_boss(boss_name: String, thresholds: Array) -> void:
	_name.text = boss_name
	_thresholds = thresholds.duplicate()
	_bar.value = 100.0
	set_phase(1)
	_bar.queue_redraw()
	show()


func set_hp(percent: float) -> void:
	_bar.value = percent


func set_phase(phase: int) -> void:
	_phase.visible = not _thresholds.is_empty()
	_phase.text = tr("ui.combat.phase") % [phase, _thresholds.size() + 1]


func get_name_text() -> String:
	return _name.text


func get_phase_text() -> String:
	return _phase.text if _phase.visible else ""


func get_hp_percent() -> float:
	return _bar.value


func get_thresholds() -> Array:
	return _thresholds.duplicate()


func _draw_notches() -> void:
	for share: float in _thresholds:
		_bar.draw_rect(Rect2(_bar.size.x * share - NOTCH_WIDTH / 2.0, 0, NOTCH_WIDTH,
				_bar.size.y), UiPalette.GOLD)
