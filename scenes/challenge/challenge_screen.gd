class_name ChallengeScreen
extends Control
## The "Défi du Conteur" (E17-6): the Conteur presents the puzzle of the day, the enemy line-up (a
## tap on one shows its skills), the imposed team and the reward; "Placer" asks for the placement.
## All rules are the core `Challenge`'s. Display only.

## "Back": to the Événements tab.
signal back_requested
## "Placer": to the placement, team locked.
signal place_requested

const SPRITE := "res://assets/sprites/storyteller/base_default_south.png"
const PORTRAIT_SIZE := Vector2(56, 56)

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _challenge: Challenge
var _catalog: MonsterCatalog
var _skills: SkillInfo
var _state: PlayerState
var _back := Button.new()
var _hint := Label.new()
var _status := Label.new()
var _target := Label.new()
var _rewards := HBoxContainer.new()
var _enemies := HBoxContainer.new()
var _skill_box := VBoxContainer.new()
var _team_title := Label.new()
var _team := HBoxContainer.new()
var _place := Button.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.challenge.title"
	title.add_theme_font_size_override("font_size", 24)
	ScreenTemplate.apply(layout, title, _back)
	_back.pressed.connect(func() -> void: back_requested.emit())
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override(&"separation", 8)
	scroll.add_child(content)

	var intro := HBoxContainer.new()
	intro.add_theme_constant_override(&"separation", 8)
	content.add_child(intro)
	var conteur := TextureRect.new()
	conteur.texture = load(SPRITE)
	conteur.custom_minimum_size = Vector2(80, 80)
	conteur.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	conteur.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	conteur.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	intro.add_child(conteur)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.size_flags_horizontal = SIZE_EXPAND_FILL
	_hint.size_flags_vertical = SIZE_SHRINK_CENTER
	intro.add_child(_hint)

	_status.theme_type_variation = &"SectionLabel"
	_target.theme_type_variation = &"SmallLabel"
	for label: Label in [_status, _target]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(label)
	_rewards.alignment = BoxContainer.ALIGNMENT_CENTER
	_rewards.add_theme_constant_override(&"separation", 4)
	content.add_child(_rewards)

	var enemies_title := Label.new()
	enemies_title.theme_type_variation = &"SectionLabel"
	enemies_title.text = "ui.challenge.enemies"
	content.add_child(enemies_title)
	_enemies.alignment = BoxContainer.ALIGNMENT_CENTER
	_enemies.add_theme_constant_override(&"separation", 4)
	content.add_child(_enemies)
	content.add_child(_skill_box)

	_team_title.theme_type_variation = &"SectionLabel"
	content.add_child(_team_title)
	_team.alignment = BoxContainer.ALIGNMENT_CENTER
	_team.add_theme_constant_override(&"separation", 4)
	content.add_child(_team)

	_place.text = "ui.challenge.place"
	_place.custom_minimum_size = Vector2(0, 56)
	_place.pressed.connect(func() -> void: place_requested.emit())
	layout.add_child(_place)
	ScreenTemplate.pin_primary(layout, [_place])


## Call once.
func setup(loader: DataLoader) -> void:
	_challenge = Challenge.load_from(loader)
	_catalog = MonsterCatalog.load_from(loader)
	_skills = SkillInfo.load_from(loader)


func show_state(state: PlayerState) -> void:
	_state = state
	var day := GameDay.of(clock.call())
	var today := _challenge.of_day(day)
	var view := _challenge.view(state, day)
	_place.disabled = today.is_empty()
	_clear(_rewards)
	_clear(_enemies)
	_clear(_skill_box)
	_clear(_team)
	if today.is_empty():
		return
	_hint.text = tr(today["hint_key"])
	_status.text = status_text(view)
	_target.text = tr("ui.challenge.target") % [today["target_turns"]]
	var rewards: Dictionary = today["rewards"].duplicate()
	rewards[Challenge.BONUS_CURRENCY] = today["bonus_mist_thread"]
	for currency: String in rewards:
		if rewards[currency] > 0:
			var chip := CurrencyChip.new()
			_rewards.add_child(chip)
			chip.show_amount(currency, rewards[currency], "+")
	for enemy: Dictionary in today["enemies"]:
		var id: String = enemy["monster_id"]
		var button := Button.new()
		button.flat = true
		button.custom_minimum_size = PORTRAIT_SIZE
		button.set_meta(&"monster_id", id)
		button.pressed.connect(show_enemy.bind(id))
		_add_portrait(button, id)
		_enemies.add_child(button)
	_team_title.text = tr("ui.challenge.team") % today["level"]
	for id: String in today["team"]:
		var holder := Control.new()
		holder.custom_minimum_size = PORTRAIT_SIZE
		_add_portrait(holder, id)
		_team.add_child(holder)
	show_enemy(today["enemies"][0]["monster_id"])


## "Non tenté", or the best turns of the day.
func status_text(view: Dictionary) -> String:
	return tr("ui.challenge.done") % view["best_turns"] if view["done"] \
			else tr("ui.challenge.not_tried")


## The name and skills of an enemy under the line-up.
func show_enemy(monster_id: String) -> void:
	_clear(_skill_box)
	var definition := _catalog.get_def(monster_id)
	var name_label := Label.new()
	name_label.text = tr("monster.%s.name" % monster_id)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skill_box.add_child(name_label)
	for skill_id: String in [definition.passive_id, definition.ultimate_id]:
		if skill_id == "":
			continue
		var card := SkillCard.new()
		_skill_box.add_child(card)
		card.show_skill(skill_id, _skills.describe(skill_id))


func get_status_text() -> String:
	return _status.text


func get_place_button() -> Button:
	return _place


func get_back_button() -> Button:
	return _back


func get_enemy_buttons() -> Array:
	return _enemies.get_children()


func get_team_size() -> int:
	return _team.get_child_count()


## The name of the enemy whose skills show.
func get_shown_enemy() -> String:
	return (_skill_box.get_child(0) as Label).text


func _add_portrait(parent: Control, monster_id: String) -> void:
	var portrait := MonsterPortrait.new()
	portrait.usual_colours = true
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(portrait)
	portrait.show_monster(monster_id, _catalog.get_def(monster_id).element, true)


static func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
