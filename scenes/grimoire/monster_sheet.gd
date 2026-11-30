class_name MonsterSheet
extends PanelContainer
## One page of the Grimoire (E7-3, E10-5), in headed sections: identity, stats, matchups, skills,
## lineage, found hidden links, where to capture, Thread of Fate, lore and the next upgrades. Each
## section has its glossary buttons. A monster not owned keeps its stats, skills and lore hidden,
## one never met its name too. Every value comes from the core.

## The player asked for the progression screen of an owned monster.
signal upgrade_requested(monster_id: String)

const LEVEL_GROWTH_ID := "stat_growth_per_level"
const STATS: Array[String] = ["hp", "atk", "def", "spd"]
## Sections in page order.
const SECTIONS: Array[String] = ["identity", "stats", "matchups", "skills", "lineage", "links",
		"sources", "thread", "lore", "upgrades"]
## The sections only an owned monster shows.
const OWNED_ONLY: Array[String] = ["skills", "lore", "upgrades"]
const UNKNOWN_NAME_KEY := "ui.grimoire.unknown_name"

## The level cap of the week given by the server, 0 if unknown; set by the owner.
var cap_source: Callable = func() -> int: return 0

var _upgrades: Upgrades
var _talents: Talents
var _leveling: Leveling
var _capture: CaptureRules
var _info: Grimoire
var _skill_info: SkillInfo
var _skill_cards: Array[SkillCard] = []
var _level_growth := 0.0
var _monster_id := ""
var _sections := {}  # section -> VBoxContainer
var _rows := {}  # section -> GlossaryRow
var _texts := {}  # section -> Label
var _stat_cells := {}  # stat -> Button
var _traits := Label.new()
var _progress := Label.new()
var _thread := Label.new()
var _thread_bar := ProgressBar.new()
var _thread_hint: Label
var _badge := ElementBadge.new()

@onready var _name: Label = %Name
@onready var _subtitle: Label = %Subtitle
@onready var _body: VBoxContainer = %Body
@onready var _close_button: Button = %CloseButton
@onready var _upgrade_button: Button = %UpgradeButton
@onready var _portrait: MonsterPortrait = %Portrait


func _ready() -> void:
	_close_button.text = tr("ui.grimoire.close")
	_close_button.pressed.connect(hide)
	_upgrade_button.text = tr("ui.grimoire.upgrade")
	_upgrade_button.pressed.connect(func() -> void: upgrade_requested.emit(_monster_id))
	_portrait.custom_minimum_size = MonsterPortrait.LARGE
	_portrait.make_tappable()
	for section in SECTIONS:
		_add_section(section)
	_build_identity()
	_build_stats()
	_build_thread()
	# The button closes the page's last section.
	_upgrade_button.reparent(_sections["upgrades"])


func setup(loader: DataLoader) -> void:
	_upgrades = Upgrades.load_from(loader)
	_talents = Talents.load_from(loader)
	_leveling = Leveling.load_from(loader)
	_capture = CaptureRules.load_from(loader)
	_info = Grimoire.load_from(loader)
	_skill_info = SkillInfo.load_from(loader)
	var balance := loader.load_table("balance")
	_level_growth = balance[LEVEL_GROWTH_ID]["value"]


func show_monster(definition: MonsterDef, state: PlayerState) -> void:
	var id := definition.id
	var owned := state.owns(id)
	_monster_id = id
	_upgrade_button.visible = owned
	var known := Grimoire.status(state, id) != Grimoire.UNKNOWN
	_name.text = tr("monster.%s.name" % id) if known else tr(UNKNOWN_NAME_KEY)
	_portrait.show_monster(id, definition.element, owned)
	_badge.element_id = definition.element
	# The portrait of an owned monster without a sprite already is this badge.
	_badge.visible = not owned or _portrait.has_sprite()
	_traits.text = "%s · %s\n%s · %s" % [tr("element.%s.name" % definition.element),
			tr("rarity.%s.name" % definition.rarity), tr("lineage.%s.name" % definition.lineage),
			tr("role.%s.name" % definition.role)]
	for section in OWNED_ONLY:
		_sections[section].visible = owned
	_subtitle.visible = owned
	_progress.visible = owned
	_show_terms("identity", [definition.element, "rarity", definition.role])
	_texts["matchups"].text = "\n".join([
			_elements_line("ui.grimoire.strong", Grimoire.strong_against(definition.element)),
			_elements_line("ui.grimoire.weak", Grimoire.weak_against(definition.element))])
	_show_terms("matchups", Array(Grimoire.strong_against(definition.element))
			+ Array(Grimoire.weak_against(definition.element)))
	_texts["lineage"].hide()
	_show_terms("lineage", [definition.lineage])
	_show_links(state, id)
	_texts["sources"].text = _sources_text(id)
	_show_thread(definition.rarity, state.get_thread_of_fate(id))
	for stat in STATS:
		_stat_cells[stat].visible = owned
	_texts["stats"].visible = not owned
	_texts["stats"].text = tr("ui.grimoire.not_captured")
	if owned:
		_show_owned(definition, state.get_monster(id))
	show()


func get_name_text() -> String:
	return _name.text


func get_traits_text() -> String:
	return _traits.text


## The current stats, one per line, or that the monster is still to capture.
func get_stats_text() -> String:
	if _texts["stats"].visible:
		return _texts["stats"].text
	return "\n".join(STATS.map(func(stat: String) -> String: return _stat_cells[stat].text))


func get_progress_text() -> String:
	return _progress.text


func get_subtitle_text() -> String:
	return _subtitle.text


func get_story_text() -> String:
	return _texts["lore"].text


## The text of a section of SECTIONS.
func get_section_text(section: String) -> String:
	return _texts[section].text


func is_section_shown(section: String) -> bool:
	return _sections[section].visible


func get_thread_text() -> String:
	return _thread.text


func get_thread_hint_text() -> String:
	return _thread_hint.text


## The glossary terms offered on the page.
func get_terms() -> Array:
	var terms := []
	for section: String in _rows:
		if _sections[section].visible:
			terms.append_array(_rows[section].get_terms())
	if _stat_cells[STATS[0]].visible:
		terms.append_array(STATS)
	return terms


func get_portrait() -> MonsterPortrait:
	return _portrait


func get_element_badge() -> ElementBadge:
	return _badge


func get_stat_button(stat: String) -> Button:
	return _stat_cells[stat]



func get_skill_cards() -> Array[SkillCard]:
	return _skill_cards



func get_upgrade_button() -> Button:
	return _upgrade_button


func get_close_button() -> Button:
	return _close_button


## A header, the glossary buttons and a text, hidden while empty.
func _add_section(section: String) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	_body.add_child(box)
	box.add_child(SectionHeader.new("ui.grimoire.section.%s" % section))
	var text := _label(&"")
	box.add_child(text)
	var row := GlossaryRow.new()
	row.visible = false
	box.add_child(row)
	_sections[section] = box
	_texts[section] = text
	_rows[section] = row


func _label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## The portrait, then the element badge beside the traits.
func _build_identity() -> void:
	var box: VBoxContainer = _sections["identity"]
	_texts["identity"].hide()
	_portrait.reparent(box)
	_portrait.size_flags_horizontal = SIZE_SHRINK_CENTER
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override(&"separation", 16)
	_badge.custom_minimum_size = Vector2(48, 48)
	_badge.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(_badge)
	_traits.theme_type_variation = &"SmallLabel"
	line.add_child(_traits)
	box.add_child(line)
	_progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_progress)
	box.move_child(_rows["identity"], -1)


## Two columns of stats, each its icon and value; a tap tells what it means.
func _build_stats() -> void:
	var box: VBoxContainer = _sections["stats"]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 8)
	box.add_child(grid)
	for stat in STATS:
		var cell := Button.new()
		cell.theme_type_variation = &"CardButton"
		cell.icon = UiIcons.texture("stat_%s" % stat, 24)
		cell.custom_minimum_size = Vector2(0, 48)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.pressed.connect(func() -> void: InfoTooltip.show_term(cell, stat))
		grid.add_child(cell)
		_stat_cells[stat] = cell


func _build_thread() -> void:
	var box: VBoxContainer = _sections["thread"]
	_texts["thread"].hide()
	_thread.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_thread)
	_thread_bar.custom_minimum_size = Vector2(0, 8)
	_thread_bar.show_percentage = false
	box.add_child(_thread_bar)
	_thread_hint = _label(&"SmallLabel")
	box.add_child(_thread_hint)
	box.move_child(_rows["thread"], -1)
	_show_terms("thread", ["thread_of_fate"])


func _show_terms(section: String, terms: Array) -> void:
	_rows[section].show_terms(terms)
	_rows[section].visible = not _rows[section].get_terms().is_empty()


func _show_owned(definition: MonsterDef, owned: Dictionary) -> void:
	# Same order as in a fight: level, awakening and relics, then stat talents.
	var current := _talents.boosted(
			_upgrades.combat_definition(definition, owned, _level_growth), owned["talents"])
	for stat in STATS:
		_stat_cells[stat].text = tr("ui.grimoire.%s" % stat) \
				% NumberFormat.compact(current.get(stat))
	_progress.text = "%s · %s" % [tr("ui.grimoire.level") % owned["level"],
			tr("ui.grimoire.awakening") % [owned["stars"], PlayerState.STARS_MAX]]
	_show_skills(definition)
	_show_terms("skills", ["energy", "ultimate"])
	_subtitle.text = tr("monster.%s.description" % definition.id)
	var key := "monster.%s.grimoire" % definition.id
	var story := tr(key)
	_texts["lore"].text = tr("ui.grimoire.blank_page") if story == key else story
	_texts["upgrades"].text = _upgrades_text(owned)
	_show_terms("upgrades", ["stars", "relics", "talents"])


## A card for the passive and one for the ultimate.
func _show_skills(definition: MonsterDef) -> void:
	for card in _skill_cards:
		card.get_parent().remove_child(card)
		card.queue_free()
	_skill_cards.clear()
	_texts["skills"].hide()
	for skill_id: String in [definition.passive_id, definition.ultimate_id]:
		if skill_id == "":
			continue
		var card := SkillCard.new()
		_sections["skills"].add_child(card)
		_sections["skills"].move_child(card, _rows["skills"].get_index())
		card.show_skill(skill_id, _skill_info.describe(skill_id))
		_skill_cards.append(card)



## What each upgrade costs next and what it improves.
func _upgrades_text(owned: Dictionary) -> String:
	var level: int = owned["level"]
	var cap := _leveling.effective_cap(cap_source.call())
	var lines: PackedStringArray = []
	if _leveling.xp_to_next(level, cap) == 0:
		lines.append(tr("ui.grimoire.next_level_max"))
	else:
		lines.append(tr("ui.grimoire.next_level") % [level + 1,
				NumberFormat.compact(_leveling.gold_to_next(level, cap)),
				NumberFormat.compact(_leveling.xp_to_next(level, cap)),
				roundi(_level_growth * 100)])
	var stars: int = owned["stars"]
	if stars >= PlayerState.STARS_MAX:
		lines.append(tr("ui.grimoire.next_star_max"))
	else:
		var cost := _upgrades.awakening_cost(stars + 1)
		lines.append(tr("ui.grimoire.next_star") % [stars + 1, cost["fragments"], cost["essences"],
				roundi(_upgrades.awakening_bonus(stars + 1) * 100)])
	lines.append(tr("ui.grimoire.next_relic") % NumberFormat.compact(_upgrades.forge_gold()))
	var tier: int = owned["talents"].find(null) + 1
	if tier == 0:
		lines.append(tr("ui.grimoire.next_talent_max"))
	else:
		var cost := _talents.tier_cost(tier)
		lines.append(tr("ui.grimoire.next_talent") % [tier, cost["min_level"], cost["essences"]])
	return "\n".join(lines)


func _show_links(state: PlayerState, id: String) -> void:
	var lines: PackedStringArray = []
	for link: Dictionary in _info.found_links(state, id):
		lines.append("%s\n%s" % [tr("ui.grimoire.link_with") % [
				tr("link.%s.name" % link["id"]), tr("monster.%s.name" % link["partner"])],
				tr("link.%s.lore" % link["id"])])
	_sections["links"].visible = not lines.is_empty()
	_texts["links"].text = "\n\n".join(lines)
	_show_terms("links", ["hidden_links"])


func _elements_line(key: String, elements: PackedStringArray) -> String:
	var names := Array(elements).map(
			func(element: String) -> String: return tr("element.%s.name" % element))
	return tr(key) % ", ".join(PackedStringArray(names))


func _sources_text(id: String) -> String:
	var sources := _info.sources(id)
	var lines: PackedStringArray = []
	for region: String in sources["campaign"]:
		lines.append(tr("ui.grimoire.source_levels") % [tr("region.%s.name" % region),
				_numbers(sources["campaign"][region])])
	if not sources["well"].is_empty():
		lines.append(tr("ui.grimoire.source_well") % _numbers(sources["well"]))
	return tr("ui.grimoire.source_none") if lines.is_empty() else "\n".join(lines)


func _numbers(numbers: Array) -> String:
	return ", ".join(PackedStringArray(numbers.map(
			func(number: int) -> String: return str(number))))


func _show_thread(rarity: String, thread: int) -> void:
	var guaranteed := _capture.guaranteed_at(rarity)
	_thread.text = tr("ui.grimoire.thread") % [thread, guaranteed]
	_thread_bar.max_value = guaranteed
	_thread_bar.value = thread
	var guardian := rarity == CaptureRules.GUARDIAN_ONLY_RARITY
	_thread_hint.text = tr("ui.grimoire.guardian_only") if guardian else ""
	_thread_hint.visible = guardian
