class_name TeamPanel
extends ColorRect
## The quick panel of a monster card (E10-4b): its stats, "Équiper" or "Retirer", and "Détails" for
## its Grimoire sheet. Display only: the owner acts on the signals.

signal toggle_requested(monster_id: String)
signal details_requested(monster_id: String)

const DIM := Color(0, 0, 0, 0.6)
const BUTTON_SIZE := Vector2(0, 48)
const STATS: Array[String] = ["hp", "atk", "def", "spd"]

var _monster_id := ""
var _name := Label.new()
var _portrait := MonsterPortrait.new()
var _level := Label.new()
var _stats := Label.new()
var _skills := VBoxContainer.new()
var _toggle := Button.new()
var _details := Button.new()
var _close := Button.new()


func _init() -> void:
	color = DIM
	visible = false
	set_anchors_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(PRESET_BOTTOM_WIDE)
	panel.grow_vertical = GROW_DIRECTION_BEGIN
	panel.offset_left = 8.0
	panel.offset_right = -8.0
	panel.offset_bottom = -8.0
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	_name.theme_type_variation = &"SectionLabel"
	box.add_child(_name)
	_portrait.custom_minimum_size = MonsterPortrait.LARGE
	_portrait.size_flags_horizontal = SIZE_SHRINK_CENTER
	box.add_child(_portrait)
	box.add_child(_level)
	box.add_child(_stats)
	_skills.add_theme_constant_override("separation", 4)
	box.add_child(_skills)
	for label: Label in [_name, _level, _stats]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toggle.theme_type_variation = &"PrimaryButton"
	_toggle.pressed.connect(func() -> void: toggle_requested.emit(_monster_id))
	_details.pressed.connect(func() -> void: details_requested.emit(_monster_id))
	_close.pressed.connect(hide)
	for button: Button in [_toggle, _details, _close]:
		button.custom_minimum_size = BUTTON_SIZE
		box.add_child(button)


func _ready() -> void:
	_details.text = tr("ui.team.details")
	_close.text = tr("ui.home.close")


## `stats` is the monster as it fights now; a bench monster cannot join a `full` team.
func show_monster(stats: MonsterDef, level: int, in_team: bool, full: bool,
		skills: SkillInfo) -> void:
	_show_skills(stats, skills)
	_monster_id = stats.id
	_name.text = tr("monster.%s.name" % stats.id)
	_portrait.show_monster(stats.id, stats.element, true)
	_level.text = tr("ui.team.level") % level
	_stats.text = " · ".join(PackedStringArray(STATS.map(func(stat: String) -> String:
		return tr("ui.grimoire.%s" % stat) % NumberFormat.compact(stats.get(stat)))))
	_toggle.text = tr("ui.team.remove" if in_team else "ui.team.equip")
	_toggle.disabled = full and not in_team
	show()


func get_skill_cards() -> Array:
	return _skills.get_children()


## Its passive and ultimate: icon and name, the rest on a tap.
func _show_skills(monster: MonsterDef, skills: SkillInfo) -> void:
	for card in _skills.get_children():
		_skills.remove_child(card)
		card.queue_free()
	for skill_id: String in [monster.passive_id, monster.ultimate_id]:
		if skill_id == "":
			continue
		var card := SkillCard.new()
		_skills.add_child(card)
		card.show_skill(skill_id, skills.describe(skill_id), true)



func get_monster_id() -> String:
	return _monster_id


func get_stats_text() -> String:
	return _stats.text


func get_toggle_button() -> Button:
	return _toggle


func get_details_button() -> Button:
	return _details


func get_close_button() -> Button:
	return _close
