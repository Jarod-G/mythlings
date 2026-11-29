class_name MonsterSheet
extends PanelContainer
## One page of the Grimoire (E7-3): portrait and stats side by side, element, rarity, lineage,
## role, skills (held to read them), Grimoire text and Thread of Fate. A monster not owned yet
## keeps its stats, skills and text hidden. Every value comes from the core.

## The player asked for the progression screen of an owned monster.
signal upgrade_requested(monster_id: String)

const LEVEL_GROWTH_ID := "stat_growth_per_level"
const STATS: Array[String] = ["hp", "atk", "def", "spd"]

var _upgrades: Upgrades
var _talents: Talents
var _capture: CaptureRules
var _level_growth := 0.0
var _monster_id := ""
var _glossary := GlossaryRow.new()

@onready var _name: Label = %Name
@onready var _portrait: MonsterPortrait = %Portrait
@onready var _badge: ElementBadge = %Element
@onready var _traits: Label = %Traits
@onready var _progress: Label = %Progress
@onready var _stats: Label = %Stats
@onready var _skills: VBoxContainer = %Skills
@onready var _detail: Label = %Detail
@onready var _story: Label = %Story
@onready var _subtitle: Label = %Subtitle
@onready var _thread: Label = %Thread
@onready var _thread_bar: ProgressBar = %ThreadBar
@onready var _thread_hint: Label = %ThreadHint
@onready var _close_button: Button = %CloseButton
@onready var _upgrade_button: Button = %UpgradeButton
@onready var _passive: LongPressButton = %Passive
@onready var _ultimate: LongPressButton = %Ultimate


func _ready() -> void:
	_traits.get_parent().add_sibling(_glossary)
	_close_button.text = tr("ui.grimoire.close")
	_close_button.pressed.connect(hide)
	_upgrade_button.text = tr("ui.grimoire.upgrade")
	_portrait.custom_minimum_size = MonsterPortrait.LARGE
	_upgrade_button.pressed.connect(func() -> void: upgrade_requested.emit(_monster_id))
	for button: LongPressButton in [_passive, _ultimate]:
		button.long_pressed.connect(_show_skill_detail.bind(button))
		button.tapped.connect(func() -> void: _detail.text = tr("ui.grimoire.skill_hint"))


func setup(loader: DataLoader) -> void:
	_upgrades = Upgrades.load_from(loader)
	_talents = Talents.load_from(loader)
	_capture = CaptureRules.load_from(loader)
	var balance := loader.load_table("balance")
	_level_growth = balance[LEVEL_GROWTH_ID]["value"]


func show_monster(definition: MonsterDef, state: PlayerState) -> void:
	var id := definition.id
	var owned := state.owns(id)
	_monster_id = id
	_upgrade_button.visible = owned
	_name.text = tr("monster.%s.name" % id)
	_portrait.show_monster(id, definition.element, owned)
	_badge.element_id = definition.element
	# The portrait of an owned monster without a sprite already is this badge.
	_badge.visible = not owned or _portrait.has_sprite()
	_traits.text = "%s · %s\n%s · %s" % [tr("element.%s.name" % definition.element),
			tr("rarity.%s.name" % definition.rarity), tr("lineage.%s.name" % definition.lineage),
			tr("role.%s.name" % definition.role)]
	_progress.visible = owned
	_skills.visible = owned
	_story.visible = owned
	_subtitle.visible = owned
	_detail.text = tr("ui.grimoire.skill_hint")
	if owned:
		_show_owned(definition, state.get_monster(id))
	else:
		_stats.text = tr("ui.grimoire.not_captured")
	_show_thread(definition.rarity, state.get_thread_of_fate(id))
	_glossary.show_terms([definition.element, definition.role, definition.lineage, "hp", "atk",
			"def", "spd", "energy", "ultimate", "thread_of_fate"])
	show()


func get_name_text() -> String:
	return _name.text


func get_traits_text() -> String:
	return _traits.text


func get_stats_text() -> String:
	return _stats.text


func get_progress_text() -> String:
	return _progress.text


func get_subtitle_text() -> String:
	return _subtitle.text


func get_story_text() -> String:
	return _story.text


func get_detail_text() -> String:
	return _detail.text


func get_thread_text() -> String:
	return _thread.text


func get_thread_hint_text() -> String:
	return _thread_hint.text


func get_glossary() -> GlossaryRow:
	return _glossary


func get_portrait() -> MonsterPortrait:
	return _portrait


func get_element_badge() -> ElementBadge:
	return _badge


func get_passive_button() -> LongPressButton:
	return _passive


func get_ultimate_button() -> LongPressButton:
	return _ultimate


func are_skills_shown() -> bool:
	return _skills.visible


func get_upgrade_button() -> Button:
	return _upgrade_button


func get_close_button() -> Button:
	return _close_button


func _show_owned(definition: MonsterDef, owned: Dictionary) -> void:
	# Same order as in a fight: level, awakening and relics, then stat talents.
	var current := _talents.boosted(
			_upgrades.combat_definition(definition, owned, _level_growth), owned["talents"])
	var lines: PackedStringArray = []
	for stat in STATS:
		lines.append(tr("ui.grimoire.%s" % stat) % NumberFormat.compact(current.get(stat)))
	_stats.text = "\n".join(lines)
	_progress.text = "%s · %s" % [tr("ui.grimoire.level") % owned["level"],
			tr("ui.grimoire.awakening") % [owned["stars"], PlayerState.STARS_MAX]]
	for entry: Array in [[_passive, "passive", definition.passive_id],
			[_ultimate, "ultimate", definition.ultimate_id]]:
		var button: LongPressButton = entry[0]
		button.text = tr("ui.grimoire.%s" % entry[1]) % tr("skill.%s.name" % entry[2])
		button.set_meta(&"skill_id", entry[2])
	_subtitle.text = tr("monster.%s.description" % definition.id)
	var key := "monster.%s.grimoire" % definition.id
	var story := tr(key)
	_story.text = tr("ui.grimoire.blank_page") if story == key else story


func _show_thread(rarity: String, thread: int) -> void:
	var guaranteed := _capture.guaranteed_at(rarity)
	_thread.text = tr("ui.grimoire.thread") % [thread, guaranteed]
	_thread_bar.max_value = guaranteed
	_thread_bar.value = thread
	var hint := tr("ui.grimoire.thread_hint") % guaranteed
	if rarity == CaptureRules.GUARDIAN_ONLY_RARITY:
		hint += "\n" + tr("ui.grimoire.guardian_only")
	_thread_hint.text = hint


func _show_skill_detail(button: LongPressButton) -> void:
	_detail.text = tr("skill.%s.description" % button.get_meta(&"skill_id"))
