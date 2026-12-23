class_name OrderPanel
extends VBoxContainer
## Pre-combat orders of one monster (E2-5, contract C1 §2): a row of target priorities and a row
## of ultimate timings, as icons. The choices come from the core (CombatLogValidator); the panel
## only shows them and reports taps.

signal order_chosen(key: String, value: String)

const GAP := 8
## The thresholds quoted in the detail texts, read from balance.csv.
const THRESHOLD_IDS := {
	"boss_below_50": "ultimate_boss_hp_threshold",
	"ally_below_30": "ultimate_ally_hp_threshold",
}

var _buttons := {}  # order value -> OrderButton
var _detail := Label.new()
var _balance: Dictionary


func _init() -> void:
	add_theme_constant_override("separation", GAP)
	alignment = BoxContainer.ALIGNMENT_END
	_detail.theme_type_variation = &"SmallLabel"
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_row("target", CombatLogValidator.TARGET_ORDERS)
	_add_row("ultimate", CombatLogValidator.ULTIMATE_ORDERS)
	_detail.hide()
	add_child(_detail)


func _ready() -> void:
	_balance = DataLoader.new().load_table("balance")


## Highlights the current orders and clears the detail text.
func show_orders(target: String, ultimate: String) -> void:
	for button: OrderButton in _buttons.values():
		button.set_selected(button.value == (target if button.key == "target" else ultimate))
	_set_detail("")


func get_button(value: String) -> OrderButton:
	return _buttons.get(value)


func get_detail_text() -> String:
	return _detail.text


## The detail of an order, with its threshold as a percentage of max HP.
func detail_of(value: String) -> String:
	var text := tr("ui.order.%s.detail" % value)
	var id: String = THRESHOLD_IDS.get(value, "")
	if id.is_empty() or not _balance.has(id):
		return text
	return text % roundi(float(_balance[id]["value"]) * 100.0)


func _set_detail(text: String) -> void:
	_detail.text = text
	_detail.visible = text != ""


func _add_row(key: String, values: Array) -> void:
	var heading := Label.new()
	heading.theme_type_variation = &"SmallLabel"
	heading.text = "ui.order.%s" % key
	add_child(heading)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", GAP)
	add_child(row)
	for value: String in values:
		var button := OrderButton.new(key, value)
		button.chosen.connect(func(b: OrderButton) -> void: order_chosen.emit(b.key, b.value))
		button.long_pressed.connect(func(b: OrderButton) -> void: _set_detail(detail_of(b.value)))
		row.add_child(button)
		_buttons[value] = button
