class_name BossCard
extends VBoxContainer
## One boss on the Boss tab (E10-21): its name, the stage, then chips (element, weakness, affix,
## attempts, record) and a line for what needs telling (lock, resting monsters). Display only.

const BADGE_SIZE := Vector2(24, 24)

var banner := HeaderBanner.new()
var stage := BossStage.new()
## A tap unfolds what the affix does.
var affix_button := Button.new()

var _chips := HFlowContainer.new()
var _element := HBoxContainer.new()
var _weakness := HBoxContainer.new()
var _attempts := Label.new()
var _record := Label.new()
var _affix_text := Label.new()
var _note := Label.new()


func _init() -> void:
	add_theme_constant_override("separation", 4)
	add_child(banner)
	add_child(stage)
	_chips.alignment = FlowContainer.ALIGNMENT_CENTER
	_chips.add_theme_constant_override("h_separation", 8)
	_chips.add_theme_constant_override("v_separation", 8)
	add_child(_chips)
	for box: HBoxContainer in [_element, _weakness]:
		box.add_theme_constant_override("separation", 4)
		_chips.add_child(_chip(box))
	affix_button.toggle_mode = true
	affix_button.custom_minimum_size = Vector2(0, 48)
	affix_button.hide()
	affix_button.toggled.connect(func(on: bool) -> void: _affix_text.visible = on)
	_chips.add_child(affix_button)
	for label: Label in [_attempts, _record]:
		_chips.add_child(_chip(label))
	for label: Label in [_affix_text, _note]:
		label.theme_type_variation = &"SmallLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.hide()
		add_child(label)


## An open boss: `element` and the elements it is weak to (ids), and its two counts.
func show_open(element: String, weak_to: PackedStringArray, attempts: String,
		record: String) -> void:
	_fill(_element, tr("element.%s.name" % element), PackedStringArray([element]))
	_fill(_weakness, tr("ui.boss.weak"), weak_to)
	_attempts.text = attempts
	_record.text = record
	_chips.show()


## A locked boss shows its silhouette and the condition only.
func show_locked() -> void:
	_chips.hide()
	show_affix("", "")


## "" hides the affix.
func show_affix(title: String, effect: String) -> void:
	affix_button.visible = title != ""
	affix_button.text = title
	_affix_text.text = effect
	if title == "":
		affix_button.button_pressed = false
	_affix_text.visible = affix_button.button_pressed


func show_note(text: String) -> void:
	_note.text = text
	_note.visible = text != ""


## What the affix does, "" while it is folded.
func get_affix_text() -> String:
	return _affix_text.text if _affix_text.visible else ""


## The name, then the chips (their elements named) and the note, one per line.
func get_text() -> String:
	var lines := PackedStringArray([banner.get_title()])
	if _chips.visible:
		lines.append_array([_element.get_meta(&"text"), _weakness.get_meta(&"text"),
				_attempts.text, _record.text])
	if _note.visible:
		lines.append(_note.text)
	return "\n".join(lines)


func _chip(content: Control) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.theme_type_variation = &"Chip"
	chip.custom_minimum_size = Vector2(0, 40)
	chip.add_child(content)
	return chip


## A label and the badges of `elements`; their names are kept for the text of the card.
func _fill(box: HBoxContainer, title: String, elements: PackedStringArray) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var label := Label.new()
	label.text = title
	box.add_child(label)
	var names := PackedStringArray()
	for element in elements:
		var badge := ElementBadge.new()
		badge.element_id = element
		badge.custom_minimum_size = BADGE_SIZE
		badge.size_flags_vertical = SIZE_SHRINK_CENTER
		box.add_child(badge)
		names.append(tr("element.%s.name" % element))
	box.set_meta(&"text", title if names.is_empty() else "%s %s" % [title, ", ".join(names)])
