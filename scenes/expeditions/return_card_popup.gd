class_name ReturnCardPopup
extends GamePopup
## "Pendant votre absence" (#875): one line per thing ready, and one button that takes them all.
## A tap outside closes it and takes nothing. Display only.

signal take_requested
signal dismissed

var _duration := GamePopup.make_line()
var _expeditions := CostLabel.new()
var _plants := CostLabel.new()
var _chest := CostLabel.new()
var _take: Button


func _init() -> void:
	super(Place.CENTER)
	for control: Control in [_duration, _expeditions, _plants, _chest]:
		add_content(control)
	_take = add_button("", true)


func _ready() -> void:
	set_title(tr("ui.return.title"))
	_take.text = tr("ui.return.take")
	_take.pressed.connect(func() -> void: take_requested.emit())
	gui_input.connect(_on_outside)
	hide()


## `found` as returned by `ReturnCard.contents`, after `away` seconds.
func show_contents(away: int, found: Dictionary) -> void:
	_duration.text = tr("ui.expeditions.duration") % [floori(away / 3600.0),
			floori((away % 3600) / 60.0)]
	var gains: Dictionary = found["expeditions"]
	_expeditions.visible = not gains.is_empty()
	if _expeditions.visible:
		var parts := PackedStringArray()
		if gains["gold"] > 0:
			parts.append("{gold}\u00a0+%d" % gains["gold"])
		if gains["cloth"] > 0:
			parts.append("{cloth}\u00a0+%d" % gains["cloth"])
		for element: String in gains["essences"]:
			parts.append("{element:%s}\u00a0+%d" % [element, gains["essences"][element]])
		var xp: Dictionary = gains["xp"]
		if not xp.is_empty():
			parts.append(tr("ui.return.xp") % xp.values()[0])
		_expeditions.show_cost(tr("ui.return.expeditions") % "  ".join(parts))
	_plants.visible = not found["plants"].is_empty()
	if _plants.visible:
		var parts := PackedStringArray()
		for currency: String in found["plants"]:
			parts.append("{%s}\u00a0+%d" % [currency, found["plants"][currency]])
		_plants.show_cost(tr("ui.return.plants") % "  ".join(parts))
	var chest: Dictionary = found["chest"]
	_chest.visible = not chest.is_empty()
	if _chest.visible:
		var rewards := tr("ui.dailies.chest_rewards") \
				% [chest["scales"], chest["awakening_shards"], chest["cloth"]]
		_chest.show_cost(tr("ui.return.chest") % rewards)
	show()


## The lines shown, plain.
func get_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for label: CostLabel in [_expeditions, _plants, _chest]:
		if label.visible:
			lines.append(label.get_plain())
	return lines


func get_take_button() -> Button:
	return _take


func close() -> void:
	hide()
	dismissed.emit()


func _on_outside(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		close()
