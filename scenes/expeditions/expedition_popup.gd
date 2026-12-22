class_name ExpeditionPopup
extends GamePopup
## "Welcome back" panel (E4-6): what the bench brought back, and one main button, bottom center,
## to collect it. Shows the gains the core computed; collecting is the caller's job.

signal collect_requested

const SECONDS_PER_HOUR := 3600
const ESSENCE_ICON_SIZE := Vector2(40, 40)

var _duration := GamePopup.make_line()
var _gold := CostLabel.new()
var _xp := GamePopup.make_line()
var _essences := HFlowContainer.new()
var _note := GamePopup.make_line()
var _collect_button: Button


func _init() -> void:
	super(Place.BOTTOM)
	_essences.add_theme_constant_override("h_separation", 16)
	_essences.add_theme_constant_override("v_separation", 8)
	_essences.alignment = FlowContainer.ALIGNMENT_CENTER
	for control: Control in [_duration, _gold, _xp, _essences, _note]:
		add_content(control)
	_collect_button = add_button("", true)


func _ready() -> void:
	set_title(tr("ui.expeditions.title"))
	_collect_button.text = tr("ui.expeditions.collect")
	_note.text = tr("ui.expeditions.team_note")
	_collect_button.pressed.connect(func() -> void: collect_requested.emit())
	# The "!" of the chest ends on the button that collects.
	Badge.attach_alert(_collect_button).show()
	hide()


## `gains` as returned by `Expeditions.pending`.
func show_gains(gains: Dictionary) -> void:
	var seconds: int = gains["seconds"]
	var hours := floori(seconds / float(SECONDS_PER_HOUR))
	var minutes := floori((seconds % SECONDS_PER_HOUR) / 60.0)
	_duration.text = tr("ui.expeditions.duration") % [hours, minutes]
	var line := tr("ui.expeditions.gold") % gains["gold"]
	if gains.get("cloth", 0) > 0:
		line += "  " + tr("ui.expeditions.cloth") % gains["cloth"]
	_gold.show_cost(line)
	# Every bench monster brings back the same XP.
	var xp: Dictionary = gains["xp"]
	_xp.visible = not xp.is_empty()
	if not xp.is_empty():
		_xp.text = tr("ui.expeditions.xp") % [xp.values()[0], xp.size()]
	for child in _essences.get_children():
		_essences.remove_child(child)
		child.queue_free()
	for element in PlayerState.ELEMENTS:
		if gains["essences"].has(element):
			_essences.add_child(_essence(element, gains["essences"][element]))
	show()


func get_duration_text() -> String:
	return _duration.text


func get_gold_text() -> String:
	return _gold.get_plain()


func get_xp_text() -> String:
	return _xp.text


## element id -> amount shown.
func get_essence_texts() -> Dictionary:
	var texts := {}
	for entry in _essences.get_children():
		texts[entry.get_child(0).element_id] = entry.get_child(1).text
	return texts


func get_collect_button() -> Button:
	return _collect_button


## The element's badge (shape, color and icon), its name and the amount.
func _essence(element: String, amount: int) -> Control:
	var entry := HBoxContainer.new()
	var badge := ElementBadge.new()
	badge.custom_minimum_size = ESSENCE_ICON_SIZE
	badge.element_id = element
	entry.add_child(badge)
	var label := Label.new()
	label.text = "+%d %s" % [amount, tr("element.%s.name" % element)]
	entry.add_child(label)
	return entry
